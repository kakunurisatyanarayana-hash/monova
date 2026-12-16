import 'credit_ledger.dart';
import 'entry_store.dart';

/// Your overall position, worked out only from what you have recorded in the app.
/// Loans and card dues are not part of it: they are shown in their own section.
/// Bank accounts are not included yet; they will be added when the app can read them.
class PositionSummary {
  const PositionSummary({
    required this.incomeCents,
    required this.spentCents,
    required this.monthIncomeCents,
    required this.monthSpentCents,
    required this.receivableCents,
    required this.payableCents,
  });

  /// All income recorded, and all spending recorded, since the first entry.
  final int incomeCents;
  final int spentCents;

  /// Income and spending recorded in the month of the date given.
  final int monthIncomeCents;
  final int monthSpentCents;

  /// What customers owe you on credit (interest included), and what you owe others on credit.
  final int receivableCents;
  final int payableCents;

  /// Money in hand from the entries: income minus spending.
  int get cashCents => incomeCents - spentCents;

  /// Cash, plus what is owed to you, minus what you owe.
  int get netCents => cashCents + receivableCents - payableCents;

  /// This month's income minus this month's spending.
  int get monthLeftCents => monthIncomeCents - monthSpentCents;
}

/// Builds the position for [today]. Pure: it reads no storage, so it can be tested directly.
PositionSummary buildPosition({
  required List<MoneyEntry> entries,
  required List<CreditAccount> accounts,
  required DateTime today,
}) {
  var income = 0;
  var spent = 0;
  var monthIncome = 0;
  var monthSpent = 0;
  for (final e in entries) {
    final inThisMonth = e.date.year == today.year && e.date.month == today.month;
    if (e.isLoanReceipt) continue;
    if (e.isIncomeEntry) {
      income += e.cents;
      if (inThisMonth) monthIncome += e.cents;
    } else {
      spent += e.cents;
      if (inThisMonth) monthSpent += e.cents;
    }
  }
  var receivable = 0;
  var payable = 0;
  for (final a in accounts) {
    final owed = computeStatement(a, today).totalCents;
    if (a.iOwe) {
      payable += owed;
    } else {
      receivable += owed;
    }
  }
  return PositionSummary(
    incomeCents: income,
    spentCents: spent,
    monthIncomeCents: monthIncome,
    monthSpentCents: monthSpent,
    receivableCents: receivable,
    payableCents: payable,
  );
}
