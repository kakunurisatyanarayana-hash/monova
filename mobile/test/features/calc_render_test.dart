import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/tools/calculator_screen.dart';
import 'package:monova_app/features/tools/gst_calculator_screen.dart';
import 'package:monova_app/features/tools/income_tax_screen.dart';
import 'package:monova_app/features/tools/loan_calculator_screen.dart';
import 'package:monova_app/features/tools/rent_calculator_screen.dart';

/// Opens each calculator at phone size and uses the controls that were not used before (expanded sections,
/// switches). Any layout or Material error fails the test.
Future<void> _open(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ProviderScope(child: MaterialApp(theme: MonovaTheme.build(Brightness.light), home: page)));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUp(() {
    AgriStore.testStorage = MemoryAgriStorage();
  });

  testWidgets('income tax opens and its metro switch can be turned on', (tester) async {
    await _open(tester, const IncomeTaxScreen());
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField).first, '1500000');
    await tester.scrollUntilVisible(find.textContaining('Calculate tax'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.textContaining('Calculate tax'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Your estimated tax'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Your estimated tax'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('More options (deductions, etc.)'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('More options (deductions, etc.)'));
    await tester.pumpAndSettle();
    final metro = find.byType(SwitchListTile).first;
    await tester.ensureVisible(metro);
    await tester.pumpAndSettle();
    final before = tester.widget<SwitchListTile>(metro).value;
    await tester.tap(metro.hitTestable());
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(metro).value, !before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the loan Charges section opens with its GST switch', (tester) async {
    await _open(tester, const LoanCalculatorScreen());
    await tester.tap(find.text('Charges (optional)'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('18% GST on service fees'), findsOneWidget);
  });

  testWidgets('rent with values entered renders its totals and year list', (tester) async {
    await _open(tester, const RentCalculatorScreen());
    await tester.enterText(find.byType(TextField).first, '15000');
    await tester.enterText(find.byType(TextField).at(1), '12');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Year by year'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Year by year'), findsOneWidget);
  });

  testWidgets('calculator backspace updates the preview from the number left', (tester) async {
    await _open(tester, const CalculatorScreen());
    for (final k in ['2', '1', '+', '3']) {
      await tester.tap(find.text(k).first);
      await tester.pump();
    }
    expect(find.text('24'), findsWidgets);
    await tester.tap(find.byIcon(Icons.backspace_outlined).first);
    await tester.pumpAndSettle();
    // "21+" should preview 21, not keep the old 24.
    expect(find.text('21'), findsWidgets);
    expect(find.text('24'), findsNothing);
  });

  testWidgets('rent input keeps focus when the result block appears', (tester) async {
    await _open(tester, const RentCalculatorScreen());
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    final before = tester.state<EditableTextState>(find.byType(EditableText).first);
    await tester.enterText(find.byType(TextField).first, '1');
    await tester.pumpAndSettle();
    final after = tester.state<EditableTextState>(find.byType(EditableText).first);
    // The first digit adds the result block above the lease card. The input must be the same widget, not rebuilt.
    expect(identical(before, after), isTrue);
  });

  testWidgets('GST renders with the remove-GST mode', (tester) async {
    await _open(tester, const GstCalculatorScreen());
    await tester.tap(find.text('Remove GST'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
