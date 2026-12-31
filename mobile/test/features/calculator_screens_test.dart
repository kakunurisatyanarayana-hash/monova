import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/tools/emi_interest_screens.dart';
import 'package:monova_app/features/tools/loan_calculator_screen.dart';

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(900, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(theme: MonovaTheme.build(Brightness.light), home: page));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    AgriStore.testStorage = MemoryAgriStorage();
  });

  testWidgets('the loan calculator is one page: loan types, inputs and the comparison are all visible at once', (tester) async {
    await _pump(tester, const LoanCalculatorScreen());
    expect(find.text('Loan type'), findsOneWidget);
    expect(find.text('Loan details'), findsOneWidget);
    expect(find.text('Type the loan amount to see the EMI and the comparison.'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Personal loan'), findsOneWidget);
  });

  testWidgets('typing an amount shows the EMI, the comparison and the schedule on the same page', (tester) async {
    await _pump(tester, const LoanCalculatorScreen());
    await tester.enterText(find.byType(TextField).first, '500000');
    await tester.pumpAndSettle();
    expect(find.text('Monthly EMI'), findsOneWidget);
    expect(find.text('Total you pay back'), findsOneWidget);
    expect(find.textContaining('Compare all loan types at'), findsOneWidget);
    expect(find.text('Repayment schedule'), findsOneWidget);
  });

  testWidgets('choosing a loan type on the row changes the loan on the same page', (tester) async {
    await _pump(tester, const LoanCalculatorScreen());
    await tester.enterText(find.byType(TextField).first, '500000');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Car loan'));
    await tester.pumpAndSettle();
    expect(find.text('Monthly EMI'), findsOneWidget);
    expect(find.textContaining('8.5%'), findsWidgets, reason: 'Car loan default rate is 8.5%');
  });

  testWidgets('the EMI calculator shows the EMI result with the default loan', (tester) async {
    await _pump(tester, const EmiCalculatorScreen());
    expect(find.text('EMI result'), findsOneWidget);
    expect(find.text('EMI amount'), findsOneWidget);
    expect(find.text('Loan tenure'), findsOneWidget);
  });

  testWidgets('the interest calculator shows the interest earned for the default inputs', (tester) async {
    await _pump(tester, const InterestCalculatorScreen());
    expect(find.text('Type the amount to see the interest.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '100000');
    await tester.pumpAndSettle();
    expect(find.text('Interest earned or owed (compound)'), findsOneWidget);
  });
}
