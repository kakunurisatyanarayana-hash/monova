import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/fees/fee_plan.dart';
import 'package:monova_app/core/fees/fee_store.dart';
import 'package:monova_app/core/fees/fee_structure.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/fees/fee_setup_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

FeePlan _seededPlan() {
  final at = DateTime(2027, 3, 1);
  return FeePlan(id: 'p1', name: 'Class 5')
      .addStudent(const FeeStudent(id: 's1', name: 'Asha'))
      .addFeeType(
        const FeeType(
          id: 't1',
          name: 'Tuition',
          defaultPaise: 50000,
          frequency: FeeFrequency.monthly,
        ),
      )
      .addSchedule(
        const FeeSchedule(
          id: 'sc1',
          name: 'Class 5 schedule',
          groupKind: FeeGroupKind.classGroup,
          lines: [ScheduleLine(feeTypeId: 't1', paise: 50000)],
        ),
      )
      .assignSchedule(
        studentIds: const ['s1'],
        scheduleId: 'sc1',
        from: DateTime(2027, 4, 1),
        months: 2,
        at: at,
      )
      .addDeposit(
        FeeDeposit(
          id: 'd1',
          studentId: 's1',
          payerName: 'Parent',
          paise: 200000,
          date: DateTime(2027, 4, 1),
          at: at,
        ),
      );
}

void _tallView(WidgetTester tester) {
  // The page is a lazy list; a tall viewport builds every section for the checks below.
  tester.view.physicalSize = const Size(800, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('fee totals fit a narrow phone with larger text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() => FeeStore.savePlans([_seededPlan()]));
    await tester.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.dark),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.35)),
          child: child!,
        ),
        home: const FeeSetupScreen(id: 'p1'),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Totals by fee type'), 200);
    expect(find.textContaining('Due \u20b91,000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'setup screen shows fee types, schedules, totals and held deposit',
    (tester) async {
      _tallView(tester);
      await tester.runAsync(() => FeeStore.savePlans([_seededPlan()]));

      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: const FeeSetupScreen(id: 'p1'),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();

      expect(find.text('Totals by fee type'), findsOneWidget);
      expect(find.text('Fee types'), findsOneWidget);
      expect(find.text('Schedules'), findsOneWidget);
      expect(find.text('Deposits'), findsOneWidget);
      expect(find.text('Class 5 schedule'), findsOneWidget);
      expect(find.textContaining('Monthly'), findsOneWidget);

      // Two monthly instalments of ₹500 each: due 1,000, nothing paid yet.
      expect(find.textContaining('Due ₹1,000'), findsOneWidget);
      expect(find.textContaining('Left ₹1,000'), findsOneWidget);

      // ₹2,000 held; nothing kept or refunded yet. Deposits do not change the fee totals.
      expect(find.textContaining('Held ₹2,000'), findsOneWidget);
      expect(find.textContaining('Kept ₹0'), findsOneWidget);
    },
  );

  testWidgets('empty plan shows empty totals and no deposits', (tester) async {
    _tallView(tester);
    await tester.runAsync(
      () => FeeStore.savePlans([FeePlan(id: 'p2', name: 'Empty')]),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.light),
        home: const FeeSetupScreen(id: 'p2'),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();

    expect(find.text('No fees yet.'), findsOneWidget);
    expect(find.text('No deposits yet.'), findsOneWidget);
    expect(find.text('Add a schedule first.'), findsOneWidget);
    expect(find.text('Add a student first.'), findsNothing);
  });
}
