import 'credit_ledger.dart';

/// Adds the customers, bills and payments in [incoming] that this phone lacks. Nothing on this phone is changed or
/// removed. A customer that exists on both sides keeps its own details; only its missing bills and payments are added.
/// Returns the combined list (sorted by name) and how many records were added.
(List<CreditAccount>, int) mergeCustomerBooks(List<CreditAccount> current, List<CreditAccount> incoming) {
  final byId = {for (final a in current) a.id: a};
  var added = 0;
  for (final inc in incoming) {
    final have = byId[inc.id];
    if (have == null) {
      byId[inc.id] = inc;
      added += 1 + inc.bills.length + inc.payments.length;
      continue;
    }
    final billIds = {for (final b in have.bills) b.id};
    final paymentIds = {for (final p in have.payments) p.id};
    final newBills = [for (final b in inc.bills) if (billIds.add(b.id)) b];
    final newPayments = [for (final p in inc.payments) if (paymentIds.add(p.id)) p];
    if (newBills.isEmpty && newPayments.isEmpty) continue;
    added += newBills.length + newPayments.length;
    byId[inc.id] = have.copyWith(
      bills: [...have.bills, ...newBills],
      payments: [...have.payments, ...newPayments],
    );
  }
  final merged = byId.values.toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return (merged, added);
}
