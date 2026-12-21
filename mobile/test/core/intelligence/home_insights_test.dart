import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/entry_store.dart';
import 'package:monova_app/core/format.dart';
import 'package:monova_app/core/intelligence/home_insights.dart';
import 'package:monova_app/core/intelligence/insight.dart';
import 'package:monova_app/core/loans.dart';
import 'package:monova_app/core/money_accounts.dart';

MoneyEntry _e(String id, String cat, int cents, DateTime d, {bool income = false}) =>
    MoneyEntry(id: id, income: income, title: 'Entry $id', category: cat, cents: cents, date: d);

MoneyAccount _bank(int cents) =>
    MoneyAccount(id: 'bank', name: 'Main bank', kind: MoneyAccountKind.bank, balanceCents: cents);

Loan _emi({String id = 'l1', String name = 'HDFC', required DateTime start}) =>
    Loan(id: id, name: name, kind: 'emi', principalCents: 1200000, startDate: start, months: 12);

void main() {
  final now = DateTime(2026, 12, 21, 9, 30);

  test('no balances recorded means no cash forecast warning', () {
    final out = buildHomeInsights(now: now, entries: const [], accounts: const [], loans: const []);
    expect(out, isEmpty);
  });

  test('an overdue EMI is urgent, verified, and opens its loan', () {
    final out = buildHomeInsights(
      now: now,
      entries: const [],
      accounts: [_bank(500000)],
      // Started 5 Nov, so the 5 Dec instalment is overdue.
      loans: [_emi(start: DateTime(2026, 11, 5))],
    );
    final overdue = out.singleWhere((i) => i.title == 'Overdue: EMI: HDFC');
    expect(overdue.severity, InsightSeverity.urgent);
    expect(overdue.verified, isTrue);
    expect(overdue.route, '/loans/l1');
    expect(out.first.severity, InsightSeverity.urgent, reason: 'urgent items come first');
  });

  test('a shortfall after an EMI is flagged, and loan repayments are not counted as daily spending', () {
    final out = buildHomeInsights(
      now: now,
      entries: [
        _e('food', 'Food', 300000, DateTime(2026, 12, 10)),
        // A large repayment in the window. If it were counted, the shortfall would start today.
        _e('repay', 'Loan repayment', 9000000, DateTime(2026, 12, 12)),
      ],
      accounts: [_bank(100000)],
      // Next instalment on 25 Dec (started 25 Nov).
      loans: [_emi(start: DateTime(2026, 11, 25))],
    );
    final shortfall = out.singleWhere((i) => i.title.startsWith('Cash may run short'));
    expect(shortfall.title, 'Cash may run short on ${dayLabel(DateTime(2026, 12, 25))}');
    expect(shortfall.verified, isFalse, reason: 'daily spending is an estimate');
    expect(shortfall.route, '/accounts');
    expect(out.any((i) => i.title == 'Due soon: EMI: HDFC'), isTrue);
  });

  test('unusual spending appears as a watch item that opens the ledger', () {
    final entries = [
      for (var i = 0; i < 6; i++) _e('n$i', 'Groceries', 10000, now.subtract(Duration(days: 10 + i))),
      _e('big', 'Groceries', 90000, now.subtract(const Duration(days: 2))),
    ];
    final out = buildHomeInsights(now: now, entries: entries, accounts: const [], loans: const []);
    final flagged = out.singleWhere((i) => i.title.startsWith('Unusually large'));
    expect(flagged.severity, InsightSeverity.watch);
    expect(flagged.route, '/ledger');
  });

  test('attention rows keep the route, mark urgency, and label estimates', () {
    final rows = insightAttentionItems(const [
      Insight(severity: InsightSeverity.urgent, title: 'A', why: 'Because', verified: false, route: '/accounts'),
      Insight(severity: InsightSeverity.watch, title: 'B', why: 'Also', verified: true),
    ]);
    expect(rows[0].route, '/accounts');
    expect(rows[0].urgent, isTrue);
    expect(rows[0].detail, 'Because (includes an estimate)');
    expect(rows[1].route, '/money', reason: 'falls back to the money hub');
    expect(rows[1].urgent, isFalse);
    expect(rows[1].detail, 'Also');
  });
}
