import 'package:flutter/material.dart';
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

  testWidgets('the loan calculator starts with Choose your loan, and shows the quick and long-term groups', (tester) async {
    await _pump(tester, const LoanCalculatorScreen());
    expect(find.text('Choose your loan'), findsOneWidget);
    expect(find.text('Quick loans'), findsOneWidget);
    expect(find.text('Long-term loans'), findsOneWidget);
    expect(find.text('Compare all loan types'), findsOneWidget);
  });

  testWidgets('a loan walks from type, to inputs with a live estimate, to the breakdown, to the amortization', (tester) async {
    await _pump(tester, const LoanCalculatorScreen());
    await tester.tap(find.text('Quick loans'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Personal loan'));
    await tester.pumpAndSettle();

    expect(find.text('Loan term'), findsOneWidget);
    expect(find.text('Interest rate'), findsOneWidget);
    expect(find.text('Type the loan amount to see the estimate.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '500000');
    await tester.pumpAndSettle();
    expect(find.text('Estimate'), findsOneWidget);
    expect(find.text('Monthly EMI'), findsOneWidget);

    await tester.tap(find.text('Calculate'));
    await tester.pumpAndSettle();
    expect(find.text('Breakdown'), findsOneWidget);
    expect(find.text('Total payable'), findsOneWidget);
    expect(find.text('EMI result'), findsOneWidget);

    await tester.tap(find.text('View amortization'));
    await tester.pumpAndSettle();
    expect(find.text('Amortization'), findsOneWidget);
    expect(find.text('Yearly'), findsOneWidget);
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
