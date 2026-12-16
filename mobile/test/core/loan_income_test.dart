import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/entry_store.dart';

void main() {
  final day = DateTime(2026, 12, 5);

  test('money borrowed is not counted as income in the month summary', () {
    final entries = [
      MoneyEntry(id: 'i1', income: true, title: 'Salary', category: 'Salary', cents: 200, date: day),
      MoneyEntry(
        id: 'loanin-1',
        income: true,
        title: 'Borrowed from QA Lender',
        category: 'Loan received',
        cents: 300,
        date: day,
      ),
    ];
    final s = monthSummary(entries, 2026, 12);
    expect(s.income, 200);
    expect(s.spent, 0);
  });

  test('a loan receipt is not an income entry, a real income is', () {
    final loan = MoneyEntry(id: 'l', income: true, title: 'x', category: 'Loan received', cents: 1, date: day);
    final pay = MoneyEntry(id: 'p', income: true, title: 'x', category: 'Salary', cents: 1, date: day);
    expect(loan.isLoanReceipt, isTrue);
    expect(loan.isIncomeEntry, isFalse);
    expect(pay.isIncomeEntry, isTrue);
  });
}
