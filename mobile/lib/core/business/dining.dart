import '../local_store.dart';
import '../credit_ledger.dart';

const diningKey = 'monova.dining.v1';

enum Tender { cash, upi, card, credit }

class OrderLine {
  const OrderLine(this.name, this.price, this.qty);
  final String name;
  final int price, qty;
  int get amount => price * qty;
  Map<String, dynamic> json() => {'name': name, 'price': price, 'qty': qty};
  factory OrderLine.read(Map j) => OrderLine(j['name'], j['price'], j['qty']);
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
  BillAmounts(this.subtotal, this.rates);
  final int subtotal;
  final BillCharges rates;
  // Round each half of GST independently to the nearest paise.
  static int _part(int base, int rate, [int divisor = 10000]) =>
      base ~/ divisor * rate +
      ((base % divisor) * rate + divisor ~/ 2) ~/ divisor;
  late final ac = _part(subtotal, rates.ac);
  // Inclusive menu prices and percentage AC already contain the tax.
  // Derive the base by subtraction so a rounding remainder never changes the bill.
  late final gross = subtotal + ac;
  late final divisor = 10000 + (rates.inclusive ? rates.gst : 0);
  late final cgst = rates.split == GstSplit.integrated
      ? 0
      : _part(gross, rates.gst, divisor * 2);
  int get sgst => rates.split == GstSplit.state ? cgst : 0;
  int get utgst => rates.split == GstSplit.territory ? cgst : 0;
  late final igst = rates.split == GstSplit.integrated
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
    this.payee = '',
    this.business = '',
    this.gstin = '',
    this.location = '',
    this.charges = const BillCharges(),
  });
  final String paymentRef, payee, business, gstin, location;
  final String id, table, customer, customerId;
  final int guests;
  final int pickup;
  final List<OrderLine> lines;
  final Tender? tender;
  final DateTime? closed;
  final bool pending;
  final BillCharges charges;
  BillAmounts get amounts =>
      charges.on(lines.fold<int>(0, (v, l) => v + l.amount));
  int get total => amounts.billed;
  bool get validCharges =>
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
    if (paymentRef.isNotEmpty) 'paymentRef': paymentRef,
    if (payee.isNotEmpty) 'payee': payee,
    if (business.isNotEmpty) 'business': business,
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

  static Future<void> save(Ticket next) async {
    final all = await load();
    if (next.tender == Tender.upi &&
        (!validTransfer(next.paymentRef) ||
            all.any((t) => t.paymentRef == next.paymentRef)))
      throw StateError('payment reference');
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

bool validTransfer(String value) => RegExp(r'^[0-9]{12}$').hasMatch(value);
bool validPayee(String value) =>
    RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._-]{1,255}@[a-zA-Z0-9.-]+$')
        .hasMatch(value);
String paymentCode(String payee, String name, Ticket bill) {
  final amount = bill.amounts.received;
  if (!validPayee(payee) || name.trim().isEmpty || amount <= 0 || !bill.open)
    throw ArgumentError();
  final fields = {
    'pa': payee,
    'pn': name.trim(),
    'tr': bill.id.replaceAll(RegExp('[^A-Za-z0-9]'), ''),
    'am': '${amount ~/ 100}.${(amount % 100).toString().padLeft(2, '0')}',
    'cu': 'INR',
  };
  return 'upi://pay?${fields.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&')}';
}
