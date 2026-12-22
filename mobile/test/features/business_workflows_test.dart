import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/dining.dart';
import 'package:monova_app/core/fees/fee_plan.dart';
import 'package:monova_app/core/fees/fee_store.dart';
import 'package:monova_app/core/format.dart';
import 'package:monova_app/core/loans.dart';
import 'package:monova_app/core/record_backup.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/credit/personal_credit_screen.dart';
import 'package:monova_app/features/dining/dining_screen.dart';
import 'package:monova_app/features/fees/fee_plan_screen.dart';
import 'package:monova_app/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const order = Ticket(
    id: 'sale-100',
    table: '1',
    guests: 3,
    customerId: 'c',
    lines: [OrderLine('Tea', 1250, 3), OrderLine('Dosa', 6000, 1)],
  );
  test('only paid bills count as collections for that day', () {
    final date = DateTime(2026, 12, 5);
    final report = DiningDay([
      order,
      for (final t in Tender.values) order.checkout(t, date),
      order.checkout(Tender.cash, date.subtract(const Duration(days: 1))),
      Ticket.read(
        order.checkout(Tender.credit, date).json()..['pending'] = false,
      ),
    ], date);
    expect(report.bills, hasLength(4));
    expect(report.collected, 29250);
    expect(report.billed, 39000);
    expect(report.amount(Tender.credit), 9750);
  });
  test(
    'saved table survives reload, cannot be double booked or charged twice',
    () async {
      await DiningStore.save(order);
      expect((await DiningStore.load()).single.guests, 3);
      final second = Ticket.read(order.json()..['id'] = 'sale-101');
      await expectLater(DiningStore.save(second), throwsStateError);
      final closed = order.checkout(Tender.upi, DateTime.now());
      await DiningStore.save(closed);
      await expectLater(DiningStore.save(closed), throwsStateError);
      await DiningStore.save(second);
      expect((await DiningStore.load()).length, 2);
      await DiningStore.cancel(second.id);
      expect((await DiningStore.load()).single.total, 9750);
    },
  );
  test('old students load, duplicate rolls are rejected within a group', () {
    final legacy = FeeStudent.fromJson({'id': 'a', 'name': 'Ravi'});
    expect(legacy.displayName, 'Ravi');
    final plan = const FeePlan(id: 'p', name: 'School').addStudent(
      const FeeStudent(id: '1', name: 'Asha', group: '5 A', roll: '2'),
    );
    expect(
      () => plan.addStudent(
        const FeeStudent(id: '2', name: 'Anu', group: '5 a', roll: '2'),
      ),
      throwsArgumentError,
    );
    expect(
      plan
          .addStudent(
            const FeeStudent(id: '2', name: 'Anu', group: '5 B', roll: '2'),
          )
          .students,
      hasLength(2),
    );
  });
  test('editing a student keeps payments and class totals in sync', () {
    final date = DateTime(2026, 12, 22);
    final plan =
        const FeePlan(
              id: 'p',
              name: 'School',
              students: [FeeStudent(id: 's', name: 'Asha')],
            )
            .addItem(
              FeeItem(
                id: 'i',
                studentId: 's',
                title: 'Tuition',
                amountPaise: 50000,
                dueDate: DateTime(2026, 12, 1),
              ),
            )
            .recordPayment(
              id: 'r',
              studentId: 's',
              payerName: 'Parent',
              paise: 10000,
              date: date,
              at: date,
            )
            .editStudent(
              const FeeStudent(id: 's', name: 'Asha', group: '5 B', roll: '7'),
            );
    final summary = plan.summariesFor(date)['s']!;
    expect(summary.overduePaise, 40000);
    expect(summary.paidPaise, plan.summaryFor('s', date).paidPaise);
    expect(plan.students.single.displayName, 'Asha · 5 B · #7');
  });
  test('backup captures both business record types', () async {
    await FeeStore.savePlans([const FeePlan(id: 'p', name: 'School')]);
    await DiningStore.save(order);
    final data = await readRecords();
    await FeeStore.savePlans([]);
    await DiningStore.cancel(order.id);
    await writeRecords(data);
    expect((await FeeStore.loadPlans()).single.name, 'School');
    expect((await DiningStore.load()).single.total, 9750);
    expect(data[FeeStore.storageKey]!.single['name'], 'School');
    expect(Ticket.read(data[diningKey]!.single).total, 9750);
  });
  Future<void> show(WidgetTester t, Widget screen) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(340, 780);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(
      ProviderScope(
        overrides: [accountsProvider.overrideWith((ref) async => [])],
        child: MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: screen,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('credit manager net includes loans', (t) async {
    await LoanStore.save([
      Loan(
        id: 'l',
        name: 'Test',
        kind: 'open',
        principalCents: 25000000,
        startDate: DateTime.now(),
      ),
    ]);
    await show(t, const PersonalCreditScreen());
    expect(find.text(money(-250000)), findsOneWidget);
  });
  testWidgets('counter order can be entered, billed and reopened', (t) async {
    await show(t, const DiningScreen());
    await t.tap(find.text('New counter order'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(1), 'Dosa');
    await t.enterText(find.byType(TextField).at(2), '60');
    await t.tap(find.byTooltip('Add item'));
    await t.pumpAndSettle();
    final confirm = find.text('Confirm Cash payment');
    await t.ensureVisible(confirm);
    await t.pumpAndSettle();
    await t.tap(confirm.hitTestable());
    await t.pumpAndSettle();
    expect(find.text('Bill details'), findsOneWidget);
    expect((await DiningStore.load()).single.total, 6000);
  });
  testWidgets('group filter and fee collection use the right student', (
    t,
  ) async {
    final day = DateTime.now();
    final plan =
        const FeePlan(
          id: 'p',
          name: 'School',
          students: [
            FeeStudent(id: '1', name: 'Asha', group: '5 A', roll: '1'),
            FeeStudent(id: '2', name: 'Arun', group: '5 B', roll: '2'),
          ],
        ).recordPayment(
          id: 'pay',
          studentId: '1',
          payerName: 'Parent',
          paise: 25000,
          date: day,
          at: day,
        );
    await FeeStore.savePlans([plan]);
    await show(t, const FeePlanScreen(id: 'p'));
    expect(find.text('Net fees collected  ${money(250)}'), findsOneWidget);
    await t.tap(find.text('5 B'));
    await t.pumpAndSettle();
    expect(find.text('Net fees collected  ${money(0)}'), findsOneWidget);
    expect(find.textContaining('Asha'), findsNothing);
    expect(find.textContaining('Arun'), findsOneWidget);
  });
}
