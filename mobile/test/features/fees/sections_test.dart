import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/fees/fee_plan.dart';
import 'package:monova_app/core/fees/fee_store.dart';
import 'package:monova_app/core/fees/fee_structure.dart';
import 'package:monova_app/core/format.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/fees/fee_plan_screen.dart';
import 'package:monova_app/features/fees/fee_totals.dart';
import 'package:shared_preferences/shared_preferences.dart';

final date = DateTime(2026, 4, 1);
FeePlan school() {
  var p = const FeePlan(id: 's', name: 'School 2026')
      .addStudent(
        const FeeStudent(
          id: 'a',
          name: 'Lakshmi',
          group: 'Class 5',
          section: 'A',
          roll: '1',
        ),
      )
      .addStudent(
        const FeeStudent(
          id: 'b',
          name: 'Ravi',
          group: 'Class 5',
          section: 'B',
          roll: '1',
        ),
      )
      .addStudent(
        const FeeStudent(
          id: 'c',
          name: 'Asha',
          group: 'Class 6',
          section: 'A',
          roll: '1',
        ),
      )
      .addFeeType(
        const FeeType(
          id: 't',
          name: 'Tuition',
          frequency: FeeFrequency.monthly,
          defaultPaise: 0,
        ),
      );
  for (final entry in {'a': 100000, 'b': 150000, 'c': 200000}.entries) {
    final id = entry.key;
    p = p.addSchedule(
      FeeSchedule(
        id: id,
        name: 'Schedule $id',
        groupKind: FeeGroupKind.classGroup,
        lines: [ScheduleLine(feeTypeId: 't', paise: entry.value)],
      ),
    );
    for (var repeat = 0; repeat < 2; repeat++) {
      p = p.assignSchedule(
        studentIds: [id],
        scheduleId: id,
        from: date,
        months: 2,
        dueDay: 5,
        at: date,
      );
    }
  }
  return p
      .recordPayment(
        id: 'pa',
        studentId: 'a',
        payerName: 'Guardian',
        paise: 230000,
        date: date,
        at: date,
      )
      .recordPayment(
        id: 'pb',
        studentId: 'b',
        payerName: 'Guardian',
        paise: 50000,
        date: date,
        at: date,
      );
}

void main() {
  test('different section fees, duplicate guard and unapplied advance', () {
    final p = FeePlan.fromJson(school().toJson());
    expect(p.items, hasLength(6));
    expect(p.students.first.section, 'A');
    expect(
      FeeStudent.fromJson({'id': 'old', 'name': 'Ana', 'group': '5A'})
          .displayName,
      'Ana · 5A',
    );
    expect(
      () => p.addStudent(
        const FeeStudent(
          id: 'd',
          name: 'Sri',
          group: 'class 5',
          section: 'a',
          roll: '1',
        ),
      ),
      throwsArgumentError,
    );
    final totals = FeeTotals(p.summariesFor(DateTime(2026, 8)).values);
    expect(
      [
        totals.due,
        totals.paid,
        totals.remaining,
        totals.overdue,
        totals.advance,
      ],
      [900000, 250000, 650000, 650000, 30000],
    );
  });
  testWidgets('select a class then a section and prepare only its students', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await FeeStore.savePlans([school()]);
    t.view.physicalSize = const Size(340, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.light),
        home: const FeePlanScreen(id: 's'),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(String text) async {
      final f = find.text(text).first;
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    Finder value(int rupees) => find.descendant(
      of: find.byType(FeeTotalsView),
      matching: find.text(money(rupees.toDouble())),
    );
    expect(value(9000), findsOneWidget);
    await tap('Class 5');
    expect(value(5000), findsOneWidget);
    expect(value(300), findsOneWidget);
    await tap('B');
    expect(value(3000), findsOneWidget);
    expect(value(500), findsOneWidget);
    expect(value(300), findsNothing);
    await tap(tr('fee_assign_title'));
    final rows = t.widgetList<CheckboxListTile>(find.byType(CheckboxListTile));
    expect(rows.map((r) => r.value), [false, true, false]);
    expect(t.takeException(), isNull);
  });
}
