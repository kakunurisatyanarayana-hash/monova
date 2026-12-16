import '../agri/farm_hierarchy.dart';
import '../agri/farm_store_json.dart';
import '../agri/quick_entry.dart';
import '../credit_ledger.dart';
import '../entry_store.dart';
import '../format.dart';
import '../i18n.dart';
import '../data_revision.dart';
import '../property_store.dart';
import '../rent_status.dart';
import 'name_sound.dart';
import 'app_screens.dart';
import 'voice_parser.dart';

/// What the assistant does with a command, before anything is saved.
/// Either it asks something ([followUps]), refuses ([problem]), answers a question ([answer]),
/// or shows a [preview] that is saved only when the user confirms through [commit].
class VoicePlan {
  const VoicePlan({
    this.problem,
    this.followUps = const [],
    this.preview = const [],
    this.answer,
    this.savedText,
    this.commit,
    this.route,
  });

  final String? problem;
  final List<String> followUps;
  final List<String> preview;
  final String? answer;

  /// Shown in the sheet after a successful save, for example "Saved ₹5,000 advance for Ravi."
  final String? savedText;

  /// A screen to open, for example /property. Opening it saves nothing.
  final String? route;

  /// Saves the previewed change. Returns null on success, or a message for the user.
  final Future<String?> Function()? commit;

  bool get canConfirm => commit != null && problem == null && followUps.isEmpty;
}

const _followUpText = {
  'customer': 'Which customer?',
  'field': 'Which field?',
  'crop': 'Which crop: paddy, cotton, maize, chilli, groundnut, turmeric or sugarcane?',
  'bags': 'How many bags?',
  'day': 'Is it today or yesterday?',
  'amount': 'How much money?',
};

int _idSeq = 0;
String _newId() => 'v${DateTime.now().microsecondsSinceEpoch}${_idSeq++}';

/// Customers whose names match what was said: exact match first, otherwise any saved name containing it.
List<Customer> matchCustomers(List<Customer> customers, String said) {
  final wanted = said.trim().toLowerCase();
  final active = [for (final c in customers) if (c.active) c];
  final exact = [for (final c in active) if (c.name.trim().toLowerCase() == wanted) c];
  if (exact.isNotEmpty) return exact;
  return [for (final c in active) if (c.name.toLowerCase().contains(wanted)) c];
}

String _rupees(int paise) => money(paise / 100);

/// Plans [c] against the saved farm and property data on [today]. Nothing is written here.
Future<VoicePlan> planVoice(
  VoiceCommand c, {
  required FarmStore farm,
  required PropertyBook book,
  required DateTime today,

  /// The saved Finance entries. Null means read them from this phone.
  List<MoneyEntry>? entries,

  /// The saved credit accounts. Null means read them from this phone.
  List<CreditAccount>? credit,
  Future<List<CreditAccount>> Function()? reloadCredit,
  Future<void> Function(List<CreditAccount>)? persistCredit,
  Future<PropertyBook> Function()? reloadProperty,
  Future<void> Function(PropertyBook)? persistProperty,
}) async {
  if (c.bags != null && c.bags! > 10000)
    return const VoicePlan(
      problem:
          'Please use at most 10,000 bags in one entry. Nothing was changed.',
    );
  if (c.amountPaise != null && c.amountPaise! > 100000000000)
    return const VoicePlan(
      problem: 'The amount is too large. Please check it before saving.',
    );
  final missing = c.missing;
  if (c.action == VoiceAction.unknown) {
    return const VoicePlan(problem: unknownEntryHelp);
  }
  if (missing.isNotEmpty) {
    return VoicePlan(
      followUps: [
        for (final m in missing) _followUpText[m] ?? 'Please add $m.',
      ],
    );
  }
  switch (c.action) {
    case VoiceAction.addBags:
      return _planBags(c, farm);
    case VoiceAction.advance:
      return _planAdvance(c, farm);
    case VoiceAction.rentPayment:
      return _planRent(c, book, today,reload:reloadProperty ?? PropertyStore.load,persist:persistProperty ?? PropertyStore.save);
    case VoiceAction.pendingQuery:
      return _planPending(c, farm, book, today);
    case VoiceAction.vacancyQuery:
      return _planVacancy(c, book, today);
    case VoiceAction.harvestQuery:
      return _planHarvest(c, farm, today);
    case VoiceAction.openScreen:
      final screen = appScreens.where((s) => s.$2 == c.route).firstOrNull;
      if (screen == null)
        return const VoicePlan(
          problem: 'That screen is not available. Nothing was changed.',
        );
      return VoicePlan(route: screen.$2, answer: 'Opening ${screen.$1}.');
    case VoiceAction.addSpending:
    case VoiceAction.addIncome:
      return _planMoney(c, today);
    case VoiceAction.moneyQuery:
      final list = entries ?? await EntryStore.loadEntries();
      return VoicePlan(
        answer: moneyAnswer(
          c.moneyQuestion ?? MoneyQuestion.spent,
          list,
          today,
        ),
      );
    case VoiceAction.addCustomerBill:
      return _planCustomerBill(
        c,
        credit ?? await (reloadCredit ?? CreditLedgerStore.load)(),
        today,
        reload: reloadCredit ?? CreditLedgerStore.load,
        persist: persistCredit ?? CreditLedgerStore.save,
      );
    case VoiceAction.customerBalance:
      return _planCustomerBalance(
        c,
        credit ?? await CreditLedgerStore.load(),
        today,
      );
    case VoiceAction.unknown:
      return const VoicePlan(problem: unknownEntryHelp);
  }
}

Future<Customer?> _oneCustomer(FarmStore farm, String said, List<String> problems) async {
  final matches = matchCustomers(await farm.customers(), said);
  if (matches.isEmpty) {
    problems.add('No customer called "$said" is saved. Check the spelling, or add the customer first.');
    return null;
  }
  if (matches.length > 1) {
    problems.add('More than one customer matches "$said": ${matches.map((m) => m.name).join(', ')}. Say the full name.');
    return null;
  }
  return matches.single;
}

/// Shown when the sentence matches nothing the assistant can do. Gives examples the user can copy.
const unknownEntryHelp = 'I did not catch an entry I can use. Try: "Ravi 500 add", "spent 500 food", '
    '"how much spent this month", "Ravi total bill how much", or "open customers".';

/// What a customer owes in total today, with interest. Answers only. Nothing is saved.
VoicePlan _planCustomerBalance(VoiceCommand c, List<CreditAccount> accounts, DateTime today) {
  final said = c.customerText!;
  final owed = [for (final a in accounts) if (!a.iOwe) a];
  final matches = matchNameIndexes([for (final a in owed) a.name], said);
  if (matches.isEmpty) {
    final names = [for (final a in owed) a.name];
    final saved = names.isEmpty ? 'No customer has a credit account yet.' : 'Saved customers: ${names.join(', ')}.';
    return VoicePlan(problem: 'No customer called $said. $saved Say the name as it is saved.');
  }
  if (matches.length > 1) {
    return VoicePlan(problem: 'More than one customer matches "$said": ${matches.map((i) => owed[i].name).join(', ')}. Say the full name.');
  }
  final account = owed[matches.single];
  final owes = computeStatement(account, today).totalCents;
  return VoicePlan(
    answer: owes <= 0 ? '${account.name} owes nothing now.' : '${account.name} owes ${_rupees(owes)} in total.',
  );
}

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December',
];

/// The answer to a money question about the month of [today], from [entries]. Pure: reads nothing from storage.
String moneyAnswer(MoneyQuestion q, List<MoneyEntry> entries, DateTime today) {
  final s = monthSummary(entries, today.year, today.month);
  final when = '${_monthNames[today.month - 1]} ${today.year}';
  final detail = 'income ${_rupees(s.income)}, spent ${_rupees(s.spent)}';
  switch (q) {
    case MoneyQuestion.spent:
      if (s.spent == 0) return 'Nothing spent in $when yet.';
      final top = [
        for (final e in spendingByCategory(entries, today.year, today.month).take(3)) '${e.key} ${_rupees(e.value)}',
      ].join(', ');
      return 'You spent ${_rupees(s.spent)} in $when. Top: $top.';
    case MoneyQuestion.income:
      if (s.income == 0) return 'No income recorded in $when yet.';
      return 'Income in $when: ${_rupees(s.income)}.';
    case MoneyQuestion.left:
      final left = s.savings;
      if (left < 0) return 'Over budget in $when by ${_rupees(-left)} ($detail).';
      return 'Left in $when: ${_rupees(left)} ($detail).';
  }
}

/// A money entry in or out: saved to Finance entries only when the user confirms.
VoicePlan _planMoney(VoiceCommand c, DateTime today) {
  final income = c.action == VoiceAction.addIncome;
  final paise = c.amountPaise!;
  final day = c.day ?? today;
  final date = DateTime(day.year, day.month, day.day);
  final category = c.category ?? (income ? 'Other income' : 'Other');
  final title = (c.description == null || c.description!.isEmpty) ? category : c.description!;
  final kind = income ? 'Income' : 'Spending';
  final entry = MoneyEntry(
    id: _newId(),
    income: income,
    title: title,
    category: category,
    cents: paise,
    date: date,
  );
  return VoicePlan(
    preview: [
      '$kind: ${_rupees(paise)}',
      'Category: $category',
      'Description: $title',
      'Date: ${dayShort(date)}',
    ],
    savedText: 'Saved ${_rupees(paise)} ${income ? 'income' : 'spending'} in $category.',
    commit: () async {
      try {
        final saved = await EntryStore.loadEntries();
        if (saved.any((e) => e.id == entry.id)) return null;
        await EntryStore.saveEntries([...saved, entry]);
        markDataChanged();
        return null;
      } catch (_) {
        return 'Could not save the entry. Please try again.';
      }
    },
  );
}

/// The positions in [names] that match [said]. Names are compared without case or spaces: an exact match wins, then any
/// name that contains what was said. If neither, the names are compared by their sounds, so a Telugu-script name
/// ("కల్పన") matches a saved "Kalpana" or "Kalpna". Pure, so it needs no storage.
List<int> matchNameIndexes(List<String> names, String said) {
  String key(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), '');
  final wanted = key(said);
  if (wanted.isEmpty) return const [];
  final exact = [for (var i = 0; i < names.length; i++) if (key(names[i]) == wanted) i];
  if (exact.isNotEmpty) return exact;
  final contains = [for (var i = 0; i < names.length; i++) if (key(names[i]).contains(wanted)) i];
  if (contains.isNotEmpty) return contains;
  final sound = nameSoundKey(said);
  if (sound.length < 2) return const [];
  return [for (var i = 0; i < names.length; i++) if (nameSoundKey(names[i]) == sound) i];
}

/// Adds a bill of the spoken amount, dated today, to a customer's account. Only accounts where the customer owes the
/// user (iOwe false) are candidates. Nothing is created, and nothing changes unless the user confirms.
VoicePlan _planCustomerBill(
  VoiceCommand c,
  List<CreditAccount> accounts,
  DateTime today, {
  required Future<List<CreditAccount>> Function() reload,
  required Future<void> Function(List<CreditAccount>) persist,
}) {
  final said = c.customerText!;
  final owed = [
    for (final a in accounts)
      if (!a.iOwe) a,
  ];
  final matches = matchNameIndexes([for (final a in owed) a.name], said);
  if (matches.isEmpty) {
    final owedByMe = [
      for (final a in accounts)
        if (a.iOwe) a,
    ];
    final theirs = matchNameIndexes([for (final a in owedByMe) a.name], said);
    if (theirs.isNotEmpty) {
      return VoicePlan(
        problem:
            '${owedByMe[theirs.first].name} is an account you owe, not a customer. Bills cannot be added to it by voice.',
      );
    }
    if (said.length > 80 || !RegExp(r"^\p{L}[\p{L}\p{M} .'’\-]*$", unicode: true).hasMatch(said)) {
      return const VoicePlan(problem: 'Please say the customer name and one amount.');
    }
    final amount = c.amountPaise!;
    final id = _newId();
    final bill = CreditBill(
      id: _newId(), date: dateOnly(c.day ?? today), billerName: said,
      description: 'Added by voice', amountCents: amount, finalCents: amount,
      notes: 'Added by voice',
    );
    final customer = CreditAccount(
      id: id, name: said, phone: '', annualRatePercent: 0, compound: false,
      bills: [bill], payments: const [],
    );
    final args = {'name': said, 'amount': _rupees(amount)};
    return VoicePlan(
      preview: [trf('voice_new_credit', args)],
      savedText: '${tr('voice_saved')} · $said · ${_rupees(amount)}',
      commit: () async {
        final fresh = await reload();
        if (fresh.any((a) => a.id == id && a.bills.any((b) => b.id == bill.id))) return null;
        if (matchNameIndexes([for (final a in fresh) a.name], said).isNotEmpty) {
          return 'An account now matches $said. Please check the command again.';
        }
        await persist([...fresh, customer]);
        markDataChanged();
        return null;
      },
    );
  }
  if (matches.length > 1) {
    return VoicePlan(
      problem:
          'More than one customer matches "$said": ${matches.map((i) => owed[i].name).join(', ')}. Say the full name.',
    );
  }
  final account = owed[matches.single];
  final paise = c.amountPaise!;
  final date = dateOnly(c.day ?? today);
  final bill = CreditBill(
    id: _newId(),
    date: date,
    billerName: account.name,
    description: 'Added by voice',
    amountCents: paise,
    finalCents: paise,
    notes: 'Added by voice',
  );
  final owesAfter = computeStatement(
    account.copyWith(bills: [...account.bills, bill]),
    dateOnly(today),
  ).totalCents;
  return VoicePlan(
    preview: [
      "Add ${_rupees(paise)} to ${account.name}'s account? (Confirm / Cancel)",
    ],
    savedText:
        'Added ${_rupees(paise)} to ${account.name}. Now owes ${_rupees(owesAfter)}.',
    commit: () async {
      try {
        // Reload, so the bill is added to what is saved now rather than to the list read when the plan was made.
        final fresh = await reload();
        final i = fresh.indexWhere((a) => a.id == account.id);
        if (i < 0)
          return '${account.name} is no longer saved. Nothing was changed.';
        if (fresh[i].iOwe || fresh[i].name != account.name) return 'This account has changed. Check it before adding the bill.';
        if (fresh[i].bills.any((b) => b.id == bill.id)) return null;
        final updated = [...fresh];
        updated[i] = fresh[i].copyWith(bills: [...fresh[i].bills, bill]);
        await persist(updated);
        markDataChanged();
        return null;
      } catch (_) {
        return 'Could not save the bill. Nothing was changed. Please try again.';
      }
    },
  );
}

Future<VoicePlan> _planBags(VoiceCommand c, FarmStore farm) async {
  final problems = <String>[];
  final customer = await _oneCustomer(farm, c.customerText!, problems);
  if (customer == null) return VoicePlan(problem: problems.join(' '));

  final periods = [...await farm.periods()];
  final ownPeriods = periods.where((p) => p.customerId == customer.id).toList();
  final fields = await farm.fields();
  final field = fields.where((f) => f.customerId == customer.id && f.name.toLowerCase() == c.fieldText!.toLowerCase()).firstOrNull;
  final crop = c.cropText!;
  final period = field == null
      ? null
      : ownPeriods.where((p) => p.fieldId == field.id && p.crop.toLowerCase() == crop.toLowerCase()).firstOrNull;

  // The next free lot number for this crop, so the user can see it before confirming.
  var lotNumber = '1';
  if (period != null) {
    var highest = 0;
    for (final l in period.lots) {
      final n = int.tryParse(l.lotNumber.trim());
      if (n != null && n > highest) highest = n;
    }
    lotNumber = '${highest + 1}';
  }
  final day = c.day!;
  final bags = c.bags!;
  final entry = QuickEntry(
    customerName: customer.name,
    fieldName: c.fieldText!,
    crop: crop,
    lotNumber: lotNumber,
    lotDate: day,
    bagWeights: List<double?>.filled(bags, null),
  );
  return VoicePlan(
    preview: [
      'Customer: ${customer.name}',
      'Field: ${c.fieldText}${field == null ? ' (new field)' : ''}',
      'Crop: $crop${period == null ? ' (new crop period)' : ''}',
      'Lot: $lotNumber, dated ${dayShort(day)}',
      'Bags: $bags (weights can be added later)',
    ],
    savedText: 'Saved $bags ${bags == 1 ? 'bag' : 'bags'} for ${customer.name}, $crop, lot $lotNumber.',
    commit: () async {
      final problem = await saveQuickEntry(farm, entry, newId: _newId);
      if (problem == null) markDataChanged();
      return problem;
    },
  );
}

Future<VoicePlan> _planAdvance(VoiceCommand c, FarmStore farm) async {
  final problems = <String>[];
  final customer = await _oneCustomer(farm, c.customerText!, problems);
  if (customer == null) return VoicePlan(problem: problems.join(' '));

  final periods = [...await farm.periods()];
  final ownPeriods = periods.where((p) => p.customerId == customer.id).toList();
  CropPeriod? latestPeriod;
  Lot? latestLot;
  for (final p in ownPeriods) {
    for (final l in p.lots) {
      if (latestLot == null || l.lotDate.isAfter(latestLot.lotDate)) {
        latestLot = l;
        latestPeriod = p;
      }
    }
  }
  if (latestPeriod == null || latestLot == null) {
    return VoicePlan(problem: '${customer.name} has no harvest lot yet, so the advance has nowhere to go. Record the harvest first.');
  }
  final paise = c.amountPaise!;
  final before = customerTotals(ownPeriods).duePaise;
  final after = before - paise;
  final lotNo = latestLot.lotNumber;
  final day = c.day!;
  return VoicePlan(
    preview: [
      'Customer: ${customer.name}',
      'Payment: ${_rupees(paise)} advance, dated ${dayShort(day)}',
      'Goes to: lot $lotNo of ${latestPeriod.crop}',
      'Due before: ${_rupees(before)}',
      'Due after: ${_rupees(after < 0 ? 0 : after)}${after < 0 ? ' (more than is due: will be refused)' : ''}',
    ],
    savedText: 'Saved ${_rupees(paise)} advance for ${customer.name}.',
    commit: () async {
      try {
        final updated = [
          for (final p in periods)
            if (p.id == latestPeriod!.id)
              CropPeriod(
                id: p.id,
                customerId: p.customerId,
                fieldId: p.fieldId,
                crop: p.crop,
                variety: p.variety,
                startDate: p.startDate,
                endDate: p.endDate,
                harvestDate: p.harvestDate,
                notes: p.notes,
                lots: [
                  for (final l in p.lots)
                    if (l.id == latestLot!.id)
                      addLotPayment(l, LotAmount(paise: paise, date: day, label: 'Advance (voice)'))
                    else
                      l,
                ],
              )
            else
              p,
        ];
        await farm.savePeriods(updated);
        markDataChanged();
        return null;
      } on ArgumentError catch (err) {
        return '${err.message}';
      }
    },
  );
}

Future<VoicePlan> _planRent(VoiceCommand c, PropertyBook book, DateTime today, {
  required Future<PropertyBook> Function() reload,
  required Future<void> Function(PropertyBook) persist,
}) async {
  final said = c.customerText!.toLowerCase();
  final people = [for (final p in book.persons) if (p.name.toLowerCase().contains(said)) p];
  if (people.isEmpty) {
    return VoicePlan(problem: 'No tenant called "${c.customerText}" is saved. Check the spelling.');
  }
  if (people.length > 1) {
    return VoicePlan(problem: 'More than one tenant matches "${c.customerText}": ${people.map((p) => p.name).join(', ')}. Say the full name.');
  }
  final person = people.single;
  final stays = [for (final t in book.staysOf(person.id)) if (t.isActiveOn(today) && t.rentCents > 0) t];
  if (stays.isEmpty) {
    return VoicePlan(problem: '${person.name} has no active stay with rent.');
  }
  if (stays.length > 1) return VoicePlan(problem:'${person.name} has more than one active stay. Open Properties and select the room before recording rent.');
  final stay = stays.single;
  final paymentId = PropertyStore.newId();
  final room = book.roomById(stay.roomId);
  final status = rentStatusFor(book, stay, today);
  final paise = c.amountPaise!;
  final day = c.day!;
  return VoicePlan(
    preview: [
      'Tenant: ${person.name}${room == null ? '' : ', room ${room.number}'}',
      'Rent payment: ${_rupees(paise)}, dated ${dayShort(day)}',
      if (status != null) 'Rent still due before this payment: ${_rupees(status.owedCents)}',
    ],
    savedText: 'Saved ${_rupees(paise)} rent from ${person.name}.',
    commit: () async {
      if (room == null) return 'The room for this stay was not found.';
      final fresh = await reload();
      final current = fresh.tenancies.where((t) => t.id == stay.id).firstOrNull;
      if (current == null || current.personId != stay.personId || current.roomId != stay.roomId || !current.isActiveOn(today)) return 'The stay has changed. Check it before recording rent.';
      if (fresh.roomById(room.id) == null) return 'The room is no longer available. Nothing was changed.';
      if (fresh.payments.any((p) => p.id == paymentId)) return null;
      final payment = Payment(
        id: paymentId,
        propertyId: room.propertyId,
        kind: 'rent',
        amountCents: paise,
        date: day,
        roomId: room.id,
        tenancyId: stay.id,
        personId: person.id,
        note: 'Recorded by voice',
      );
      await persist(fresh.copyWith(payments:[...fresh.payments,payment]));
      return null;
    },
  );
}

Future<VoicePlan> _planPending(VoiceCommand c, FarmStore farm, PropertyBook book, DateTime today) async {
  final problems = <String>[];
  final customers = matchCustomers(await farm.customers(), c.customerText!);
  if (customers.length == 1) {
    final periods = [...await farm.periods()];
    final mine = periods.where((p) => p.customerId == customers.single.id).toList();
    final due = customerTotals(mine).duePaise;
    return VoicePlan(answer: '${customers.single.name} has ${_rupees(due)} pending.');
  }
  if (customers.length > 1) {
    return VoicePlan(problem: 'More than one customer matches "${c.customerText}": ${customers.map((m) => m.name).join(', ')}.');
  }
  final tenants = [for (final p in book.persons) if (p.name.toLowerCase().contains(c.customerText!.toLowerCase())) p];
  if (tenants.length == 1) {
    var owed = 0;
    for (final t in book.staysOf(tenants.single.id)) {
      final s = rentStatusFor(book, t, today);
      if (s != null) owed += s.owedCents;
    }
    return VoicePlan(answer: '${tenants.single.name} has ${_rupees(owed)} rent due.');
  }
  problems.add('No customer or tenant called "${c.customerText}" is saved.');
  return VoicePlan(problem: problems.join(' '));
}

VoicePlan _planVacancy(VoiceCommand c, PropertyBook book, DateTime today) {
  final lines = <String>[];
  final want = c.sharing;
  for (final room in book.rooms) {
    if (room.archived) continue;
    if (want != null && room.beds != want) continue;
    final free = snapshotRoom(room, book.tenancies, today).availableBeds;
    if (free <= 0) continue;
    final property = book.properties.where((p) => p.id == room.propertyId).firstOrNull;
    lines.add('${property?.name ?? 'Property'}, room ${room.number}: $free ${free == 1 ? 'bed' : 'beds'} free');
  }
  final label = want == null ? 'Rooms with vacancy' : 'Vacancy in $want-sharing rooms';
  if (lines.isEmpty) {
    return VoicePlan(answer: want == null ? 'No rooms have a free bed right now.' : 'No $want-sharing room has a free bed right now.');
  }
  return VoicePlan(answer: '$label:\n${lines.join('\n')}');
}

Future<VoicePlan> _planHarvest(VoiceCommand c, FarmStore farm, DateTime today) async {
  final day = c.day!;
  final customers = {for (final cu in await farm.customers()) cu.id: cu.name};
  final lines = <String>[];
  for (final p in await farm.periods()) {
    for (final l in p.lots) {
      if (l.lotDate.year == day.year && l.lotDate.month == day.month && l.lotDate.day == day.day) {
        lines.add('${customers[p.customerId] ?? 'Customer'}, ${p.crop}, lot ${l.lotNumber}, ${l.bagCount} bags');
      }
    }
  }
  if (lines.isEmpty) return VoicePlan(answer: 'No harvest lots dated ${dayShort(day)}.');
  return VoicePlan(answer: 'Lots dated ${dayShort(day)}:\n${lines.join('\n')}');
}
