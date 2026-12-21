import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/entry_store.dart';
import 'package:monova_app/core/intelligence/anomaly_detector.dart';
import 'package:monova_app/core/intelligence/cash_flow_forecast.dart';
import 'package:monova_app/core/intelligence/due_watch.dart';
import 'package:monova_app/core/intelligence/insight.dart';

MoneyEntry _entry(String id, String cat, int cents, DateTime d, {bool income = false}) => MoneyEntry(
  id: id,
  income: income,
  title: 'Entry $id',
  category: cat,
  cents: cents,
  date: d,
);

void main() {
  final today = DateTime(2026, 12, 21);

  group('CashFlowForecaster', () {
    test('no shortfall when recorded dues are covered by the opening balance', () {
      final f = CashFlowForecaster.forecast(
        today: today,
        openingCents: 100000,
        scheduled: [
          ScheduledFlow(on: DateTime(2026, 12, 24), cents: 61000, label: 'EMI', verified: true),
        ],
      );
      expect(f.shortfallOn, isNull);
      expect(f.lowestCents, 39000);
      expect(f.usesEstimate, isFalse);
      expect(f.insights, isEmpty);
    });

    test('estimated daily spending produces a shortfall that is flagged as an estimate', () {
      final f = CashFlowForecaster.forecast(
        today: today,
        openingCents: 100000,
        dailySpendCents: 10000,
        scheduled: [
          ScheduledFlow(on: DateTime(2026, 12, 24), cents: 61000, label: 'EMI', verified: true),
        ],
      );
      // Day 0..3: 90000, 80000, 70000, then 60000 - 61000 = -1000 on 24 Dec.
      expect(f.shortfallOn, DateTime(2026, 12, 24));
      expect(f.usesEstimate, isTrue);
      expect(f.insights, hasLength(1));
      expect(f.insights.single.severity, InsightSeverity.urgent);
      expect(f.insights.single.verified, isFalse);
    });

    test('a shortfall from recorded dues only is verified', () {
      final f = CashFlowForecaster.forecast(
        today: today,
        openingCents: 10000,
        scheduled: [
          ScheduledFlow(on: DateTime(2026, 12, 23), cents: 20000, label: 'Rent', verified: true),
        ],
      );
      expect(f.shortfallOn, DateTime(2026, 12, 23));
      expect(f.insights.single.verified, isTrue);
    });

    test('an unconfirmed receipt makes the shortfall path unverified', () {
      final f = CashFlowForecaster.forecast(
        today: today,
        openingCents: 0,
        scheduled: [
          ScheduledFlow(on: DateTime(2026, 12, 23), cents: 20000, label: 'Rent', verified: true),
        ],
        // Expected receipt is not counted in the balance until it arrives: this one arrives later.
        whatIf: [],
      );
      expect(f.insights.single.verified, isTrue);

      final withExpected = CashFlowForecaster.forecast(
        today: today,
        openingCents: 0,
        scheduled: [
          ScheduledFlow(on: DateTime(2026, 12, 21), cents: 30000, label: 'Expected rent', verified: false, isInflow: true),
          ScheduledFlow(on: DateTime(2026, 12, 23), cents: 50000, label: 'Rent', verified: true),
        ],
      );
      expect(withExpected.shortfallOn, DateTime(2026, 12, 23));
      expect(withExpected.insights.single.verified, isFalse);
    });

    test('dues dated before today are applied on the first day', () {
      final f = CashFlowForecaster.forecast(
        today: today,
        openingCents: 5000,
        scheduled: [
          ScheduledFlow(on: DateTime(2026, 12, 1), cents: 8000, label: 'Late EMI', verified: true),
        ],
      );
      expect(f.days.first.balanceCents, -3000);
      expect(f.shortfallOn, today);
    });

    test('a what-if decision changes only the projection, not the scheduled records', () {
      final scheduled = [
        ScheduledFlow(on: DateTime(2026, 12, 25), cents: 1000, label: 'Bill', verified: true),
      ];
      final base = CashFlowForecaster.forecast(today: today, openingCents: 5000, scheduled: scheduled);
      final tested = CashFlowForecaster.forecast(
        today: today,
        openingCents: 5000,
        scheduled: scheduled,
        whatIf: [ScheduledFlow(on: DateTime(2026, 12, 22), cents: 9000, label: 'New loan EMI', verified: true)],
      );
      expect(base.shortfallOn, isNull);
      expect(tested.shortfallOn, DateTime(2026, 12, 22));
      expect(scheduled, hasLength(1));
      expect(scheduled.single.cents, 1000);
      // The same scheduled list still gives the same base result.
      expect(CashFlowForecaster.forecast(today: today, openingCents: 5000, scheduled: scheduled).lowestCents, base.lowestCents);
    });

    test('average daily spending ignores income and entries outside the window', () {
      final entries = [
        _entry('a', 'Food', 300000, DateTime(2026, 12, 10)),
        _entry('b', 'Salary', 900000, DateTime(2026, 12, 5), income: true),
        _entry('c', 'Old', 999999, DateTime(2026, 9, 1)),
      ];
      // 30-day window before 21 Dec: 300000 / 30 = 10000.
      expect(CashFlowForecaster.averageDailySpendCents(entries, today), 10000);
    });
  });

  group('AnomalyDetector', () {
    test('flags an entry far above its category, and not a normal one', () {
      final entries = [
        for (var i = 0; i < 6; i++) _entry('n$i', 'Groceries', 10000 + i * 100, today.subtract(Duration(days: 10 + i))),
        _entry('big', 'Groceries', 90000, today.subtract(const Duration(days: 2))),
        _entry('normal', 'Groceries', 10300, today.subtract(const Duration(days: 3))),
      ];
      final found = AnomalyDetector.expenseOutliers(entries, today: today);
      expect(found, hasLength(1));
      expect(found.single.title, contains('Entry big'));
      expect(found.single.verified, isTrue);
    });

    test('needs enough other entries before it flags anything', () {
      final entries = [
        _entry('a', 'Travel', 1000, today.subtract(const Duration(days: 1))),
        _entry('b', 'Travel', 1000, today.subtract(const Duration(days: 2))),
        _entry('big', 'Travel', 90000, today.subtract(const Duration(days: 3))),
      ];
      expect(AnomalyDetector.expenseOutliers(entries, today: today), isEmpty);
    });

    test('income and future-dated entries are ignored', () {
      final entries = [
        for (var i = 0; i < 6; i++) _entry('n$i', 'Pay', 10000, today.subtract(Duration(days: 10 + i))),
        _entry('income', 'Pay', 900000, today.subtract(const Duration(days: 2)), income: true),
        _entry('future', 'Pay', 900000, today.add(const Duration(days: 2))),
      ];
      expect(AnomalyDetector.expenseOutliers(entries, today: today), isEmpty);
    });
  });

  group('DueWatch', () {
    test('overdue payments are urgent, overdue collections are watch, and far dates are left out', () {
      final items = [
        DueItem(title: 'Phone bill', cents: 49900, on: DateTime(2026, 12, 18), verified: true),
        DueItem(title: 'Ravi loan', cents: 200000, on: DateTime(2026, 12, 15), verified: true, isIncoming: true),
        DueItem(title: 'Insurance', cents: 120000, on: DateTime(2026, 12, 25), verified: true),
        DueItem(title: 'Next year tax', cents: 50000, on: DateTime(2027, 6, 1), verified: true),
      ];
      final out = DueWatch.review(today: today, items: items);
      expect(out.map((i) => i.title), [
        'Overdue: Phone bill',
        'Collect Ravi loan',
        'Due soon: Insurance',
      ]);
      expect(out[0].severity, InsightSeverity.urgent);
      expect(out[1].severity, InsightSeverity.watch);
    });

    test('an estimated date keeps its insight unverified', () {
      final out = DueWatch.review(
        today: today,
        items: [DueItem(title: 'Estimated bill', cents: 1000, on: DateTime(2026, 12, 22), verified: false)],
      );
      expect(out.single.verified, isFalse);
    });
  });
}
