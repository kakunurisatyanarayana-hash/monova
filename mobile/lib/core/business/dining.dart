import '../local_store.dart';
import '../credit_ledger.dart';

const diningKey = 'monova.dining.v1';

enum Tender { cash, upi, card, credit }

class OrderLine {
  const OrderLine(
    this.name,
    this.price,
    this.qty, {
    this.code = '',
    this.discount = 0,
    this.gst,
  });
  final String code;
  final int discount;
  final int? gst;
  bool get valid =>
      discount >= 0 &&
      discount < price &&
      (gst == null || (gst! >= 0 && gst! <= 10000)) &&
      (code.isEmpty ||
          RegExp(r'^(?:[0-9]{4}|[0-9]{6}|[0-9]{8})$').hasMatch(code));
  final String name;
  final int price, qty;
  int get amount => (price - discount) * qty;
  Map<String, dynamic> json() => {
    'name': name,
    'price': price,
    'qty': qty,
    if (code.isNotEmpty) 'code': code,
    if (discount != 0) 'discount': discount,
    if (gst != null) 'gst': gst,
  };
  factory OrderLine.read(Map j) => OrderLine(
    j['name'],
    j['price'],
    j['qty'],
    code: j['code'] ?? '',
    discount: j['discount'] ?? 0,
    gst: j['gst'],
  );
}

// Rates are hundredths of a percent. Use integer paise on Android and web.
enum GstSplit {
  state,
  territory,
  integrated;

  String get label => switch (this) {
    GstSplit.state => 'CGST + SGST',
    GstSplit.territory => 'CGST + UTGST',
    GstSplit.integrated => 'IGST',
  };
}

class BillCharges {
  const BillCharges({
    this.ac = 0,
    this.gst = 0,
    this.tip = 0,
    this.inclusive = false,
    this.split = GstSplit.state,
  });
  final bool inclusive;
  final GstSplit split;
  final int ac, gst, tip;
  bool get valid => [ac, gst, tip].every((n) => n >= 0 && n <= 10000);
  bool get enabled => ac != 0 || gst != 0 || tip != 0;
  BillAmounts on(int subtotal) => BillAmounts(subtotal, this);
  BillAmounts forItems(List<OrderLine> lines) {
    final totals = <int, int>{};
    for (final l in lines) {
      final rate = l.gst ?? gst;
      totals[rate] = (totals[rate] ?? 0) + l.amount;
    }
    final sum = totals.values.fold<int>(0, (a, b) => a + b);
    if (totals.isEmpty || totals.length == 1 && totals.containsKey(gst)) {
      return on(sum);
    }
    // Round each GST component once per rate group, after line discounts.
    return BillAmounts(sum, this, [
      for (final e in totals.entries)
        BillCharges(
          ac: ac,
          gst: e.key,
          inclusive: inclusive,
          split: split,
        ).on(e.value),
    ]);
  }

  Map<String, dynamic> json() => {
    'ac': ac,
    'gst': gst,
    'tip': tip,
    if (inclusive) 'inclusive': true,
    if (split != GstSplit.state) 'split': split.name,
  };
  factory BillCharges.read(Map? j) => BillCharges(
    inclusive: j?['inclusive'] == true,
    split: j?['split'] == null
        ? GstSplit.state
        : GstSplit.values.byName(j!['split']),
    ac: j?['ac'] ?? 0,
    gst: j?['gst'] ?? 0,
    tip: j?['tip'] ?? 0,
  );
}

class BillAmounts {
  BillAmounts(this.subtotal, this.rates, [this.groups = const []]);
  final List<BillAmounts> groups;
  bool get taxableItems =>
      groups.isEmpty ? rates.gst > 0 : groups.any((g) => g.rates.gst > 0);
  int get taxableSales => groups.isEmpty
      ? (rates.gst > 0 ? taxable : 0)
      : groups.fold<int>(0, (v, g) => v + g.taxableSales);
  final int subtotal;
  final BillCharges rates;
  // Round each half of GST independently to the nearest paise.
  static int _part(int base, int rate, [int divisor = 10000]) =>
      base ~/ divisor * rate +
      ((base % divisor) * rate + divisor ~/ 2) ~/ divisor;
  late final int ac = groups.isEmpty
      ? _part(subtotal, rates.ac)
      : groups.fold<int>(0, (v, g) => v + g.ac);
  // Inclusive menu prices and percentage AC already contain the tax.
  // Derive the base by subtraction so a rounding remainder never changes the bill.
  late final gross = subtotal + ac;
  late final divisor = 10000 + (rates.inclusive ? rates.gst : 0);
  late final int cgst = groups.isNotEmpty
      ? groups.fold<int>(0, (v, g) => v + g.cgst)
      : rates.split == GstSplit.integrated
      ? 0
      : _part(gross, rates.gst, divisor * 2);
  int get sgst => rates.split == GstSplit.state ? cgst : 0;
  int get utgst => rates.split == GstSplit.territory ? cgst : 0;
  late final int igst = groups.isNotEmpty
      ? groups.fold<int>(0, (v, g) => v + g.igst)
      : rates.split == GstSplit.integrated
      ? _part(gross, rates.gst, divisor)
      : 0;
  int get tax => cgst + sgst + utgst + igst;
  late final taxable = rates.inclusive ? gross - tax : gross;
  late final billed = taxable + tax;
  late final tip = _part(subtotal, rates.tip);
  int get received => billed + tip;
}

class Ticket {
  const Ticket({
    required this.id,
    required this.table,
    required this.guests,
    required this.lines,
    this.pickup = 0,
    this.customer = '',
    this.customerId = '',
    this.tender,
    this.closed,
    this.pending = false,
    this.paymentRef = '',
    this.providerId = '',
    this.payee = '',
    this.business = '',
    this.gstin = '',
    this.location = '',
    this.serial = '',
    this.returnOf = '',
    this.originalNumber = '',
    this.reason = '',
    this.returned = const {},
    this.delta = const {},
    this.invoice = const {},
    this.charges = const BillCharges(),
  });
  final String serial, returnOf, originalNumber, reason;
  final Map<String, int> returned, delta;
  final Map<String, String> invoice;
  bool get isReturn => returnOf.isNotEmpty;
  int amount(String key, int fallback) =>
      isReturn ? -(delta[key] ?? 0) : fallback;
  final String providerId;
  final String paymentRef, payee, business, gstin, location;
  final String id, table, customer, customerId;
  final int guests;
  final int pickup;
  final List<OrderLine> lines;
  final Tender? tender;
  final DateTime? closed;
  final bool pending;
  final BillCharges charges;
  BillAmounts get amounts => charges.forItems(lines);
  int get total => amount('billed', amounts.billed);
  bool get validCharges =>
      lines.every((l) => l.valid) &&
      charges.valid &&
      amounts.received <= 9007199254740991 &&
      (charges.tip == 0 || (tender != null && tender != Tender.credit));
  bool get open => closed == null;
  Ticket checkout(
    Tender method,
    DateTime now, {
    String reference = '',
    String account = '',
  }) {
    if (!charges.valid ||
        lines.any((l) => !l.valid) ||
        amounts.received > 9007199254740991 ||
        (method == Tender.credit && charges.tip != 0) ||
        !open ||
        lines.isEmpty ||
        total <= 0 ||
        lines.any((l) => l.price <= 0 || l.qty <= 0 || l.name.trim().isEmpty)) {
      throw StateError('Check the items before billing.');
    }
    if (method == Tender.credit && customerId.isEmpty) {
      throw StateError('Select a customer for credit.');
    }
    return Ticket(
      id: id,
      table: table,
      guests: guests,
      pickup: pickup,
      lines: lines,
      customer: customer,
      customerId: customerId,
      tender: method,
      invoice: invoice,
      paymentRef: reference,
      payee: account,
      business: business,
      gstin: gstin,
      location: location,
      closed: now,
      pending: method == Tender.credit,
      charges: charges,
    );
  }

  Map<String, dynamic> json() => {
    'id': id,
    'table': table,
    if (providerId.isNotEmpty) 'providerId': providerId,
    if (paymentRef.isNotEmpty) 'paymentRef': paymentRef,
    if (payee.isNotEmpty) 'payee': payee,
    if (business.isNotEmpty) 'business': business,
    if (serial.isNotEmpty) 'serial': serial,
    if (invoice.isNotEmpty) 'invoice': invoice,
    if (isReturn) ...{
      'returnOf': returnOf,
      'originalNumber': originalNumber,
      'reason': reason,
      'returned': returned,
      'delta': delta,
    },
    if (location.isNotEmpty) 'location': location,
    if (gstin.isNotEmpty) 'gstin': gstin,
    'guests': guests,
    if (pickup > 0) 'pickup': pickup,
    'customer': customer,
    'customerId': customerId,
    'lines': lines.map((l) => l.json()).toList(),
    'tender': tender?.name,
    'closed': closed?.toIso8601String(),
    'pending': pending,
    'charges': charges.json(),
  };
  factory Ticket.read(Map j) => Ticket(
    id: j['id'],
    table: j['table'],
    serial: j['serial'] ?? '',
    invoice: Map<String, String>.from(j['invoice'] ?? {}),
    returnOf: j['returnOf'] ?? '',
    originalNumber: j['originalNumber'] ?? '',
    reason: j['reason'] ?? '',
    returned: Map<String, int>.from(j['returned'] ?? {}),
    delta: Map<String, int>.from(j['delta'] ?? {}),
    providerId: j['providerId'] ?? '',
    paymentRef: j['paymentRef'] ?? '',
    payee: j['payee'] ?? '',
    business: j['business'] ?? '',
    gstin: j['gstin'] ?? '',
    location: j['location'] ?? '',
    guests: j['guests'],
    pickup: j['pickup'] as int? ?? 0,
    customer: j['customer'],
    customerId: j['customerId'],
    lines: [for (final l in j['lines']) OrderLine.read(l)],
    tender: j['tender'] == null ? null : Tender.values.byName(j['tender']),
    closed: DateTime.tryParse(j['closed'] ?? ''),
    pending: j['pending'] == true,
    charges: BillCharges.read(j['charges']),
  );
}

class DiningDay {
  DiningDay(Iterable<Ticket> all, DateTime date)
    : bills = all.where((t) {
        final d = t.closed?.toLocal();
        return !t.pending &&
            d != null &&
            d.year == date.year &&
            d.month == date.month &&
            d.day == date.day;
      }).toList();
  final List<Ticket> bills;
  int amount(Tender method) =>
      bills.where((t) => t.tender == method).fold(0, (sum, t) => sum + t.total);
  int get collected =>
      amount(Tender.cash) + amount(Tender.upi) + amount(Tender.card);
  int tipsFor(Tender method) => bills
      .where((t) => t.tender == method)
      .fold<int>(0, (sum, t) => sum + t.amounts.tip);
  int get tips => bills.fold(0, (sum, t) => sum + t.amounts.tip);
  int get billed => collected + amount(Tender.credit);
}

class DiningStore {
  static Future<List<Ticket>> load() async => [
    for (final j in (await LocalStore.open()).readList(diningKey, strict: true))
      Ticket.read(j),
  ];

  static String serialFor(
    List<Ticket> all,
    DateTime date,
    String series,
    bool credit,
  ) {
    if (!RegExp(r'^[A-Z0-9]{1,3}$').hasMatch(series)) {
      throw StateError('series');
    }
    final year = date.month < 4 ? date.year - 1 : date.year;
    final prefix = "$series-${credit ? 'C' : 'I'}$year-";
    var n = 0;
    for (final bill in all) {
      if (bill.serial.startsWith(prefix)) {
        final value = int.parse(bill.serial.substring(prefix.length));
        if (value > n) {
          n = value;
        }
      }
    }
    if (n >= 999999) {
      throw StateError('series');
    }
    return '$prefix${(n + 1).toString().padLeft(6, '0')}';
  }

  static List<int> available(Ticket source, List<Ticket> all) {
    final n = [for (final l in source.lines) l.qty];
    for (final note in all.where((t) => t.returnOf == source.id)) {
      note.returned.forEach((i, q) => n[int.parse(i)] -= q);
    }
    return n;
  }

  // Recalculate the remainder, so repeated partial returns cannot create
  // additional rounding paise. Tips are voluntary and excluded.
  static Future<void> refund(
    String sourceId,
    Map<String, int> quantities,
    String reason,
    DateTime now,
  ) async {
    final all = await load();
    final source = all.singleWhere((t) => t.id == sourceId);
    if (source.open ||
        source.isReturn ||
        source.pending ||
        source.tender == Tender.credit ||
        source.closed!.isAfter(now) ||
        reason.trim().isEmpty ||
        quantities.isEmpty) {
      throw StateError('return');
    }
    final before = available(source, all);
    final after = [...before];
    for (final e in quantities.entries) {
      final i = int.tryParse(e.key);
      if (i == null ||
          i < 0 ||
          i >= before.length ||
          i.toString() != e.key ||
          e.value <= 0 ||
          e.value > before[i]) {
        throw StateError('quantity');
      }
      after[i] -= e.value;
    }
    List<OrderLine> items(List<int> qty) => [
      for (final (i, q) in qty.indexed)
        if (q > 0) OrderLine.read({...source.lines[i].json(), 'qty': q}),
    ];
    Map<String, int> amounts(List<int> qty) {
      final a = source.charges.forItems(items(qty));
      return {
        'subtotal': a.subtotal,
        'ac': a.ac,
        'taxableSales': a.taxableSales,
        'cgst': a.cgst,
        'sgst': a.sgst,
        'utgst': a.utgst,
        'igst': a.igst,
        'billed': a.billed,
      };
    }

    final a = amounts(before), b = amounts(after);
    final serial = serialFor(all, now, source.invoice['series'] ?? 'M', true);
    final note = Ticket(
      id: 'return-$serial',
      table: '',
      guests: 0,
      lines: items([
        for (var i = 0; i < before.length; i++) before[i] - after[i],
      ]),
      tender: source.tender,
      closed: now,
      invoice: source.invoice,
      business: source.business,
      gstin: source.gstin,
      customer: source.customer,
      serial: serial,
      returnOf: source.id,
      originalNumber:
          "${source.serial.isEmpty ? source.id : source.serial} · ${source.closed!.toIso8601String().substring(0, 10)}",
      reason: reason.trim(),
      returned: quantities,
      charges: BillCharges.read({...source.charges.json(), 'tip': 0}),
      delta: {for (final k in a.keys) k: a[k]! - b[k]!},
    );
    if (note.total >= 0 || all.any((t) => t.id == note.id)) {
      throw StateError('return');
    }
    await _write([note, ...all]);
  }

  static Future<void> save(Ticket next) async {
    final all = await load();
    if (next.isReturn) {
      throw StateError('return');
    }
    if (!next.open) {
      next = Ticket.read({
        ...next.json(),
        'serial': serialFor(
          all,
          next.closed!,
          next.invoice['series'] ?? 'M',
          false,
        ),
      });
    }
    if (next.providerId.isNotEmpty &&
        (next.open ||
            next.tender != Tender.upi ||
            !validProviderPayment(next.providerId) ||
            all.any((t) => t.providerId == next.providerId))) {
      throw StateError('payment reference');
    }
    if (next.tender == Tender.upi &&
        (!validTransfer(next.paymentRef) ||
            all.any((t) => t.paymentRef == next.paymentRef))) {
      throw StateError('payment reference');
    }
    if (all.any((t) => t.id == next.id && !t.open)) {
      throw StateError('Bill already issued. Refresh to view it.');
    }
    if (next.pickup > 0 &&
        (next.table.isNotEmpty ||
            all.any((t) => t.id != next.id && t.pickup == next.pickup))) {
      throw StateError('Pickup number is already in use.');
    }
    if (next.table.isNotEmpty &&
        all.any(
          (t) =>
              t.id != next.id && t.table == next.table && (t.open || t.pending),
        )) {
      throw StateError('This table already has an order.');
    }
    if (!next.validCharges ||
        next.lines.isEmpty ||
        next.guests < 1 ||
        next.lines.any(
          (l) => l.name.trim().isEmpty || l.price < 1 || l.qty < 1,
        ) ||
        next.total > 9007199254740991) {
      throw StateError('Check quantity and price.');
    }
    await _write([next, ...all.where((t) => t.id != next.id)]);
    if (next.pending) await postCredit(next);
  }

  static Future<void> _write(List<Ticket> all) async =>
      (await LocalStore.open()).writeList(diningKey, [
        for (final t in all) t.json(),
      ]);
  static Future<void> cancel(String id) async {
    final all = await load();
    await _write(all.where((t) => t.id != id || !t.open).toList());
  }

  // Persist the pending ticket first. If interrupted, retry with the same ledger ID.
  static Future<void> postCredit(Ticket ticket) async {
    final all = await load();
    final index = all.indexWhere((t) => t.id == ticket.id && t.pending);
    if (index < 0) return;
    final t = all[index];
    final accounts = await CreditLedgerStore.load();
    final i = accounts.indexWhere((a) => a.id == t.customerId && !a.iOwe);
    if (i < 0) {
      throw StateError('Customer unavailable. Check the customer book.');
    }
    final account = accounts[i];
    if (!account.bills.any((b) => b.id == t.id)) {
      final bill = CreditBill(
        id: t.id,
        date: t.closed!,
        billerName: account.name,
        description: t.lines.map((l) => '${l.qty} x ${l.name}').join(', '),
        amountCents: t.total,
        finalCents: t.total,
      );
      accounts[i] = account.copyWith(bills: [...account.bills, bill]);
      await CreditLedgerStore.save(accounts);
    }
    all[index] = Ticket.read(t.json()..['pending'] = false);
    await _write(all);
  }
}

bool validProviderPayment(Object? id) =>
    id is String && RegExp(r'^pay_[a-zA-Z0-9]+$').hasMatch(id);

bool capturedForBill(Map<String, dynamic>? data, int amount) =>
    amount > 0 &&
    data != null &&
    data['state'] == 'captured' &&
    data['amount'] is int &&
    data['amount'] == amount &&
    data['rrn'] is String &&
    validTransfer(data['rrn'] as String) &&
    validProviderPayment(data['payment']);

bool validTransfer(String value) => RegExp(r'^[0-9]{12}$').hasMatch(value);
bool validPayee(String value) =>
    RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._-]{1,255}@[a-zA-Z0-9.-]+$')
        .hasMatch(value);
String paymentCode(String payee, String name, Ticket bill) {
  final amount = bill.amounts.received;
  if (!validPayee(payee) || name.trim().isEmpty || amount <= 0 || !bill.open) {
    throw ArgumentError();
  }
  final fields = {
    'pa': payee,
    'pn': name.trim(),
    'tr': bill.id.replaceAll(RegExp('[^A-Za-z0-9]'), ''),
    'am': '${amount ~/ 100}.${(amount % 100).toString().padLeft(2, '0')}',
    'cu': 'INR',
  };
  return 'upi://pay?${fields.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&')}';
}
