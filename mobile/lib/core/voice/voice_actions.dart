import 'package:flutter/foundation.dart' show compute;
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
import 'local_commands.dart' show voiceDestination;
import 'app_screens.dart';
import 'voice_parser.dart';
import 'voice_world.dart';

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

  AppLang? replyLanguage,

  /// The saved Finance entries. Null means read them from this phone.
  List<MoneyEntry>? entries,

  /// The saved credit accounts. Null means read them from this phone.
  List<CreditAccount>? credit,
  Future<List<CreditAccount>> Function()? reloadCredit,
  Future<void> Function(List<CreditAccount>)? persistCredit,
  Future<PropertyBook> Function()? reloadProperty,
  Future<void> Function(PropertyBook)? persistProperty,
}) async {
  final language = replyLanguage ?? currentLang;
  final te = language == AppLang.te;
  if (c.bags != null && c.bags! > 10000) {
    return VoicePlan(
      problem: te ? 'ఒకేసారి గరిష్ఠంగా 10,000 బస్తాలు నమోదు చేయవచ్చు.' :
          'Please use at most 10,000 bags in one entry. Nothing was changed.',
    );
  }
  if (c.amountPaise != null && c.amountPaise! > 100000000000) {
    return VoicePlan(
      problem: te ? 'మొత్తం చాలా ఎక్కువగా ఉంది. సరిచూసి మళ్లీ చెప్పండి.' : 'The amount is too large. Please check it before saving.',
    );
  }
  final missing = c.missing;
  if (c.action == VoiceAction.unknown) {
    return VoicePlan(problem: te ? 'అర్థం కాలేదు. దయచేసి మరోసారి చెప్పండి.' : unknownEntryHelp);
  }
  if (missing.isNotEmpty) {
    return VoicePlan(
      followUps: [
        for (final m in missing)
          if (te) const {'customer':'ఏ కస్టమర్?', 'field':'ఏ పొలం?', 'crop':'ఏ పంట?', 'bags':'ఎన్ని బస్తాలు?', 'day':'ఈరోజా లేక నిన్నా?', 'amount':'ఎంత మొత్తం?'}[m] ?? 'మరిన్ని వివరాలు చెప్పండి.'
          else _followUpText[m] ?? 'Please add $m.',
      ],
    );
  }
  switch (c.action) {
    case VoiceAction.addBags:
      return _planBags(c, farm, te);
    case VoiceAction.advance:
      return _planAdvance(c, farm, te);
    case VoiceAction.rentPayment:
      return _planRent(c, book, today,te: te,reload:reloadProperty ?? PropertyStore.load,persist:persistProperty ?? PropertyStore.save);
    case VoiceAction.pendingQuery:
      return _planPending(c, farm, book, today, te);
    case VoiceAction.vacancyQuery:
      return _planVacancy(c, book, today, te);
    case VoiceAction.roomOccupants:
      return _planRoomOccupants(c, book, today, te);
    case VoiceAction.festivalQuery:
      // The festival calculation takes a while, so it runs off the UI thread.
      return VoicePlan(answer: await compute(_festivalTextFor, [today, c.monthOnly, te]));
    case VoiceAction.worldTimeQuery:
      final city = cityZoneFor(c.cityText ?? '');
      if (city == null) {
        return VoicePlan(problem: te ? 'ఆ ప్రాంతం కనిపించలేదు.' : 'I could not find that city or country.');
      }
      return VoicePlan(
        answer: worldTimeAnswer(zone: city.zone, label: city.label, nowUtc: DateTime.now().toUtc(), telugu: te),
      );
    case VoiceAction.harvestQuery:
      return _planHarvest(c, farm, today, te);
    case VoiceAction.openScreen:
      final screen = appScreens.where((s) => s.$2 == c.route).firstOrNull;
      if (screen == null) {
        return const VoicePlan(
          problem: 'That screen is not available. Nothing was changed.',
        );
      }
      return VoicePlan(route: screen.$2, answer: te ? voiceDestination(screen.$2, language) : 'Opening ${screen.$1}.');
    case VoiceAction.addSpending:
    case VoiceAction.addIncome:
      return _planMoney(c, today, te);
    case VoiceAction.moneyQuery:
      final list = entries ?? await EntryStore.loadEntries();
      return VoicePlan(
        answer: moneyAnswer(
          c.moneyQuestion ?? MoneyQuestion.spent,
          list,
          today, telugu: te,
        ),
      );
    case VoiceAction.addCustomerBill:
      return _planCustomerBill(
        c,
        credit ?? await (reloadCredit ?? CreditLedgerStore.load)(),
        today,
        language: language,
        reload: reloadCredit ?? CreditLedgerStore.load,
        persist: persistCredit ?? CreditLedgerStore.save,
      );
    case VoiceAction.customerBalance:
      return _planCustomerBalance(
        c,
        credit ?? await (reloadCredit ?? CreditLedgerStore.load)(),
        today, te,
      );
    case VoiceAction.unknown:
      return VoicePlan(problem: te ? 'అర్థం కాలేదు. దయచేసి మరోసారి చెప్పండి.' : unknownEntryHelp);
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
VoicePlan _planCustomerBalance(VoiceCommand c, List<CreditAccount> accounts, DateTime today, bool te) {
  final said = c.customerText!;
  final owed = [for (final a in accounts) if (!a.iOwe) a];
  final matches = matchNameIndexes([for (final a in owed) a.name], said);
  if (matches.isEmpty) {
    if (te) return VoicePlan(problem: '$said పేరుతో కస్టమర్ కనిపించలేదు. పేరు సరిచూసి మళ్లీ చెప్పండి.');
    final names = [for (final a in owed) a.name];
    final saved = names.isEmpty ? 'No customer has a credit account yet.' : 'Saved customers: ${names.join(', ')}.';
    return VoicePlan(problem: 'No customer called $said. $saved Say the name as it is saved.');
  }
  if (matches.length > 1) {
    if (te) return const VoicePlan(problem: 'ఈ పేరుతో ఒకరి కంటే ఎక్కువ మంది ఉన్నారు. పూర్తి పేరు చెప్పండి.');
    return VoicePlan(problem: 'More than one customer matches "$said": ${matches.map((i) => owed[i].name).join(', ')}. Say the full name.');
  }
  final account = owed[matches.single];
  final owes = computeStatement(account, today).totalCents;
  return VoicePlan(
    answer: te ? (owes <= 0 ? '${account.name} బాకీ ఏమీ లేదు.' : '${account.name} మొత్తం బాకీ ${_rupees(owes)}.') : owes <= 0 ? '${account.name} owes nothing now.' : '${account.name} owes ${_rupees(owes)} in total.',
  );
}

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December',
];

/// The answer to a money question about the month of [today], from [entries]. Pure: reads nothing from storage.
String moneyAnswer(MoneyQuestion q, List<MoneyEntry> entries, DateTime today, {bool telugu = false}) {
  final s = monthSummary(entries, today.year, today.month);
  if (telugu) {
    return switch (q) {
      MoneyQuestion.spent => 'ఈ నెల ఖర్చు ${_rupees(s.spent)}.',
      MoneyQuestion.income => 'ఈ నెల ఆదాయం ${_rupees(s.income)}.',
      MoneyQuestion.left => s.savings < 0 ? 'ఈ నెల ఆదాయం కంటే ఖర్చు ${_rupees(-s.savings)} ఎక్కువ.' : 'ఈ నెల మిగిలిన మొత్తం ${_rupees(s.savings)}.',
    };
  }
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
VoicePlan _planMoney(VoiceCommand c, DateTime today, bool te) {
  final income = c.action == VoiceAction.addIncome;
  final paise = c.amountPaise!;
  final day = c.day ?? today;
  final date = DateTime(day.year, day.month, day.day);
  final category = c.category ?? (income ? 'Other income' : 'Other');
  final title = (c.description == null || c.description!.isEmpty) ? category : c.description!;
  final kind = te ? (income ? 'ఆదాయం' : 'ఖర్చు') : (income ? 'Income' : 'Spending');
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
      '${te ? "వర్గం" : "Category"}: $category',
      '${te ? "వివరణ" : "Description"}: $title',
      '${te ? "తేదీ" : "Date"}: ${dayShort(date)}',
    ],
    savedText: te ? '${income ? "ఆదాయం" : "ఖర్చు"} ${_rupees(paise)} నమోదు చేశాను.' : 'Saved ${_rupees(paise)} ${income ? 'income' : 'spending'} in $category.',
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
  required AppLang language,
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
      if (language == AppLang.te) return const VoicePlan(problem: 'ఇది మీరు చెల్లించాల్సిన ఖాతా. కస్టమర్ పేరు సరిచూడండి.');
      return VoicePlan(
        problem:
            '${owedByMe[theirs.first].name} is an account you owe, not a customer. Bills cannot be added to it by voice.',
      );
    }
    if (said.length > 80 || !RegExp(r"^\p{L}[\p{L}\p{M} .'’\-]*$", unicode: true).hasMatch(said)) {
      return VoicePlan(problem: language == AppLang.te ? 'కస్టమర్ పేరు, ఒక మొత్తం చెప్పండి.' : 'Please say the customer name and one amount.');
    }
    final amount = c.amountPaise!;
    final id = _newId();
    final bill = CreditBill(
      id: _newId(), date: dateOnly(c.day ?? today), billerName: said,
      description: 'Added by voice', amountCents: amount, finalCents: amount,
      notes: 'Added by voice', enteredAt: DateTime.now(),
    );
    final customer = CreditAccount(
      id: id, name: said, phone: '', annualRatePercent: 0, compound: false,
      bills: [bill], payments: const [],
    );

    return VoicePlan(
      preview: [translatedLabel('voice_new_credit', language).replaceAll('{name}', said).replaceAll('{amount}', _rupees(amount))],
      savedText: '${translatedLabel('voice_saved', language)} · $said · ${_rupees(amount)}',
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
    if (language == AppLang.te) return const VoicePlan(problem: 'ఈ పేరుతో ఒకరి కంటే ఎక్కువ మంది ఉన్నారు. పూర్తి పేరు చెప్పండి.');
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
    enteredAt: DateTime.now(),
  );
  final owesAfter = computeStatement(
    account.copyWith(bills: [...account.bills, bill]),
    dateOnly(today),
  ).totalCents;
  return VoicePlan(
    preview: [
      if (language == AppLang.te) '${account.name} ఖాతాలో ${_rupees(paise)} బిల్లు జోడించాలా?' else "Add ${_rupees(paise)} to ${account.name}'s account? (Confirm / Cancel)",
    ],
    savedText: language == AppLang.te ? '${account.name} ఖాతాలో ${_rupees(paise)} జోడించాను. మొత్తం బాకీ ${_rupees(owesAfter)}.' :
        'Added ${_rupees(paise)} to ${account.name}. Now owes ${_rupees(owesAfter)}.',
    commit: () async {
      try {
        // Reload, so the bill is added to what is saved now rather than to the list read when the plan was made.
        final fresh = await reload();
        final i = fresh.indexWhere((a) => a.id == account.id);
        if (i < 0) {
          return '${account.name} is no longer saved. Nothing was changed.';
        }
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

Future<VoicePlan> _planBags(VoiceCommand c, FarmStore farm, bool te) async {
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
      '${te ? "కస్టమర్" : "Customer"}: ${customer.name}',
      '${te ? "పొలం" : "Field"}: ${c.fieldText}${field == null ? (te ? ' (కొత్త పొలం)' : ' (new field)') : ''}',
      '${te ? "పంట" : "Crop"}: $crop${period == null ? (te ? ' (కొత్త పంట కాలం)' : ' (new crop period)') : ''}',
      '${te ? "లాట్" : "Lot"}: $lotNumber, ${te ? "తేదీ" : "dated"} ${dayShort(day)}',
      '${te ? "బస్తాలు" : "Bags"}: $bags (${te ? "బరువులు తర్వాత జోడించవచ్చు" : "weights can be added later"})',
    ],
    savedText: te ? '${customer.name} కోసం $bags బస్తాలు నమోదు చేశాను.' : 'Saved $bags ${bags == 1 ? 'bag' : 'bags'} for ${customer.name}, $crop, lot $lotNumber.',
    commit: () async {
      final problem = await saveQuickEntry(farm, entry, newId: _newId);
      if (problem == null) markDataChanged();
      return problem;
    },
  );
}

Future<VoicePlan> _planAdvance(VoiceCommand c, FarmStore farm, bool te) async {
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
      '${te ? "కస్టమర్" : "Customer"}: ${customer.name}',
      '${te ? "చెల్లింపు" : "Payment"}: ${_rupees(paise)} ${te ? "అడ్వాన్స్" : "advance"}, ${te ? "తేదీ" : "dated"} ${dayShort(day)}',
      if (te) 'లాట్ $lotNo · ${latestPeriod.crop}' else 'Goes to: lot $lotNo of ${latestPeriod.crop}',
      '${te ? "ముందు బాకీ" : "Due before"}: ${_rupees(before)}',
      '${te ? "తర్వాత బాకీ" : "Due after"}: ${_rupees(after < 0 ? 0 : after)}${after < 0 ? (te ? ' (బాకీ కంటే ఎక్కువ, నమోదు చేయలేరు)' : ' (more than is due: will be refused)') : ''}',
    ],
    savedText: te ? '${customer.name} అడ్వాన్స్ ${_rupees(paise)} నమోదు చేశాను.' : 'Saved ${_rupees(paise)} advance for ${customer.name}.',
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

Future<VoicePlan> _planRent(VoiceCommand c, PropertyBook book, DateTime today, {required bool te,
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
      '${te ? "అద్దెదారు" : "Tenant"}: ${person.name}${room == null ? '' : ', ${te ? "గది" : "room"} ${room.number}'}',
      '${te ? "అద్దె చెల్లింపు" : "Rent payment"}: ${_rupees(paise)}, ${te ? "తేదీ" : "dated"} ${dayShort(day)}',
      if (status != null) '${te ? "చెల్లింపుకు ముందు అద్దె బాకీ" : "Rent still due before this payment"}: ${_rupees(status.owedCents)}',
    ],
    savedText: te ? '${person.name} నుంచి ${_rupees(paise)} అద్దె నమోదు చేశాను.' : 'Saved ${_rupees(paise)} rent from ${person.name}.',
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

Future<VoicePlan> _planPending(VoiceCommand c, FarmStore farm, PropertyBook book, DateTime today, bool te) async {
  final problems = <String>[];
  final customers = matchCustomers(await farm.customers(), c.customerText!);
  if (customers.length == 1) {
    final periods = [...await farm.periods()];
    final mine = periods.where((p) => p.customerId == customers.single.id).toList();
    final due = customerTotals(mine).duePaise;
    return VoicePlan(answer: te ? '${customers.single.name} బాకీ ${_rupees(due)}.' : '${customers.single.name} has ${_rupees(due)} pending.');
  }
  if (customers.length > 1) {
    if (te) return const VoicePlan(problem: 'ఒకరి కంటే ఎక్కువ మంది ఉన్నారు. పూర్తి పేరు చెప్పండి.');
    return VoicePlan(problem: 'More than one customer matches "${c.customerText}": ${customers.map((m) => m.name).join(', ')}.');
  }
  final tenants = [for (final p in book.persons) if (p.name.toLowerCase().contains(c.customerText!.toLowerCase())) p];
  if (tenants.length == 1) {
    var owed = 0;
    for (final t in book.staysOf(tenants.single.id)) {
      final s = rentStatusFor(book, t, today);
      if (s != null) owed += s.owedCents;
    }
    return VoicePlan(answer: te ? '${tenants.single.name} అద్దె బాకీ ${_rupees(owed)}.' : '${tenants.single.name} has ${_rupees(owed)} rent due.');
  }
  if (te) return const VoicePlan(problem: 'ఈ పేరుతో కస్టమర్ లేదా అద్దెదారు కనిపించలేదు.');
  problems.add('No customer or tenant called "${c.customerText}" is saved.');
  return VoicePlan(problem: problems.join(' '));
}

/// Who is in the room with the number said, in every property that has one. Answers only; nothing is saved.
VoicePlan _planRoomOccupants(VoiceCommand c, PropertyBook book, DateTime today, bool te) {
  final number = c.roomNumber!;
  final lines = <String>[];
  for (final room in book.rooms) {
    if (room.archived || room.number.trim().toLowerCase() != number.toLowerCase()) continue;
    final snap = snapshotRoom(room, book.tenancies, today);
    final property = book.properties.where((p) => p.id == room.propertyId).firstOrNull;
    final place = property?.name ?? (te ? 'ఆస్తి' : 'Property');
    if (snap.occupants.isEmpty) {
      final free = snap.availableBeds;
      lines.add(te
          ? '$place, గది ${room.number}: ఖాళీ, $free పడకలు'
          : '$place, room ${room.number}: empty, $free ${free == 1 ? 'bed' : 'beds'} free');
      continue;
    }
    final people = [
      for (final t in snap.occupants) t.wholeRoom ? '${t.name} (whole room)' : '${t.name} (bed ${t.bed})',
    ];
    lines.add('$place, ${te ? 'గది' : 'room'} ${room.number}: ${people.join(', ')}');
  }
  if (lines.isEmpty) {
    return VoicePlan(problem: te ? 'గది $number నమోదు కాలేదు.' : 'No room $number is saved.');
  }
  return VoicePlan(answer: lines.join('\n'));
}

VoicePlan _planVacancy(VoiceCommand c, PropertyBook book, DateTime today, bool te) {
  final lines = <String>[];
  final want = c.sharing;
  for (final room in book.rooms) {
    if (room.archived) continue;
    if (want != null && room.beds != want) continue;
    final free = snapshotRoom(room, book.tenancies, today).availableBeds;
    if (free <= 0) continue;
    final property = book.properties.where((p) => p.id == room.propertyId).firstOrNull;
    if (te) { lines.add('${property?.name ?? ""} గది ${room.number}లో $free పడకలు ఖాళీగా ఉన్నాయి.'); continue; }
    lines.add('${property?.name ?? 'Property'}, room ${room.number}: $free ${free == 1 ? 'bed' : 'beds'} free');
  }
  if (te) return VoicePlan(answer: lines.isEmpty ? 'ప్రస్తుతం పడకలు ఖాళీగా లేవు.' : lines.join('\n'));
  final label = want == null ? 'Rooms with vacancy' : 'Vacancy in $want-sharing rooms';
  if (lines.isEmpty) {
    return VoicePlan(answer: want == null ? 'No rooms have a free bed right now.' : 'No $want-sharing room has a free bed right now.');
  }
  return VoicePlan(answer: '$label:\n${lines.join('\n')}');
}

Future<VoicePlan> _planHarvest(VoiceCommand c, FarmStore farm, DateTime today, bool te) async {
  final day = c.day!;
  final customers = {for (final cu in await farm.customers()) cu.id: cu.name};
  final lines = <String>[];
  for (final p in await farm.periods()) {
    for (final l in p.lots) {
      if (l.lotDate.year == day.year && l.lotDate.month == day.month && l.lotDate.day == day.day) {
        if (te) { lines.add('${customers[p.customerId] ?? ""}, ${p.crop}, లాట్ ${l.lotNumber}, ${l.bagCount} బస్తాలు'); continue; }
        lines.add('${customers[p.customerId] ?? 'Customer'}, ${p.crop}, lot ${l.lotNumber}, ${l.bagCount} bags');
      }
    }
  }
  if (lines.isEmpty) return VoicePlan(answer: te ? '${dayShort(day)} నాడు పంట నమోదు కాలేదు.' : 'No harvest lots dated ${dayShort(day)}.');
  return VoicePlan(answer: te ? '${dayShort(day)} పంట వివరాలు\n${lines.join("\n")}' : 'Lots dated ${dayShort(day)}:\n${lines.join('\n')}');
}

/// Festival text for [compute]: arguments are today (DateTime), monthOnly (bool) and telugu (bool).
String _festivalTextFor(List<Object> args) => festivalAnswer(
  today: args[0] as DateTime,
  monthOnly: args[1] as bool,
  telugu: args[2] as bool,
);
