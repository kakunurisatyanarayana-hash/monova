import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/fees/fee_plan.dart';
import 'package:monova_app/core/fees/fee_store.dart';
import 'package:monova_app/core/fees/fee_structure.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/fees/student_fees_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('student page shows that student\'s deposits and not others', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final at = DateTime(2027, 4, 1);
    final plan = FeePlan(id: 'p1', name: 'Class 5')
        .addStudent(const FeeStudent(id: 's1', name: 'Asha'))
        .addStudent(const FeeStudent(id: 's2', name: 'Ravi'))
        .addDeposit(
          FeeDeposit(
            id: 'd1',
            studentId: 's1',
            payerName: 'Parent',
            paise: 200000,
            date: at,
            at: at,
          ),
        )
        .addDeposit(
          FeeDeposit(
            id: 'd2',
            studentId: 's2',
            payerName: 'Uncle',
            paise: 50000,
            date: at,
            at: at,
          ),
        );
    await tester.runAsync(() => FeeStore.savePlans([plan]));

    await tester.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.light),
        home: const StudentFeesScreen(planId: 'p1', studentId: 's1'),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();

    expect(find.text('Deposits'), findsOneWidget);
    expect(
      find.textContaining('Received ₹2,000.00 from Parent'),
      findsOneWidget,
    );
    expect(find.textContaining('Uncle'), findsNothing);
    expect(find.text('Add deposit'), findsOneWidget);
  });
}
