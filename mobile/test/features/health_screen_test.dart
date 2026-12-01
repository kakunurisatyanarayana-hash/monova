import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/health/health_screen.dart';
import 'package:monova_app/core/health_history.dart';

Future<void> pumpHealth(WidgetTester tester) async {
  await tester.pumpWidget(MaterialApp(
    theme: MonovaTheme.build(Brightness.light),
    home: const HealthScreen(),
  ));
  await tester.pumpAndSettle();
}

/// The form is a list, so items below the screen are built only after scrolling to them.
Finder scrollable() => find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first;

Future<void> enter(WidgetTester tester, String label, String value) async {
  final field = find.widgetWithText(TextField, label);
  await tester.scrollUntilVisible(field, 300, scrollable: scrollable());
  await tester.enterText(field, value);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.scrollUntilVisible(target, 300, scrollable: scrollable());
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    HealthHistory.testStorage = MemoryHealthStorage();
  });

  testWidgets('the form opens with the main fields and the body-area notes', (tester) async {
    await pumpHealth(tester);
    expect(find.text('About you'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Age (years)'), findsOneWidget);
    expect(find.textContaining('not a medical diagnosis'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('Where you notice'), 300, scrollable: scrollable());
  });

  testWidgets('a wrong age is refused with a clear message', (tester) async {
    await pumpHealth(tester);
    await enter(tester, 'Age (years)', '150');
    await enter(tester, 'Height (cm)', '160');
    await enter(tester, 'Weight (kg)', '72');
    await tapText(tester, 'See my summary');
    expect(find.text('Age should be between 1 and 120.'), findsOneWidget);
    expect(find.textContaining('Your BMI is'), findsNothing);
  });

  testWidgets('the spec example shows the BMI, overweight headline and the abdominal focus', (tester) async {
    await pumpHealth(tester);
    await enter(tester, 'Age (years)', '28');
    await enter(tester, 'Height (cm)', '160');
    await enter(tester, 'Weight (kg)', '72');
    await enter(tester, 'Waist (cm)', '95');
    await tapText(tester, 'See my summary');

    expect(find.textContaining('Your BMI is 28.1'), findsOneWidget);
    expect(find.textContaining('overweight range'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('Abdominal health'), 300, scrollable: scrollable());
    expect(find.textContaining('Abdominal health'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Save this check on this phone'), 300, scrollable: scrollable());
    expect(find.text('Save this check on this phone'), findsOneWidget);
  });

  testWidgets('feet, inches and pounds give the same BMI as metric', (tester) async {
    await pumpHealth(tester);
    await enter(tester, 'Age (years)', '30');
    await tapText(tester, 'ft / in');
    await enter(tester, 'Feet', '5');
    await enter(tester, 'Inches', '7');
    await tapText(tester, 'lb');
    await enter(tester, 'Weight (lb)', '154.3');
    await tapText(tester, 'See my summary');
    // 5 ft 7 in and 154.3 lb is about 70 kg, a BMI of about 24.2.
    expect(find.textContaining('Your BMI is 24.2'), findsOneWidget);
  });

  testWidgets('a saved check appears in the history on the same screen', (tester) async {
    await pumpHealth(tester);
    await enter(tester, 'Age (years)', '28');
    await enter(tester, 'Height (cm)', '160');
    await enter(tester, 'Weight (kg)', '72');
    await tapText(tester, 'See my summary');
    await tapText(tester, 'Save this check on this phone');
    await tester.scrollUntilVisible(find.textContaining('BMI 28.1'), 300, scrollable: scrollable());
    expect(find.textContaining('BMI 28.1'), findsOneWidget);
  });
}
