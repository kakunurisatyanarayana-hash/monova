import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/health_history.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/health/health_screen.dart';

Future<void> pumpHealth(WidgetTester tester) async {
  await tester.pumpWidget(MaterialApp(
    theme: MonovaTheme.build(Brightness.light),
    home: const HealthScreen(),
  ));
  await tester.pumpAndSettle();
}

/// Only the current step is on screen, so each field is found on its own step.
Future<void> enter(WidgetTester tester, String label, String value) async {
  final field = find.widgetWithText(TextField, label);
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.scrollUntilVisible(target, 300, scrollable: find.byType(Scrollable).last);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    HealthHistory.testStorage = MemoryHealthStorage();
  });

  testWidgets('the first step shows the sex choice, age and the privacy note', (tester) async {
    await pumpHealth(tester);
    expect(find.text('Step 1 of 4'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Age (years)'), findsOneWidget);
    expect(find.textContaining('not a medical diagnosis'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Height (cm)'), findsNothing);
  });

  testWidgets('a wrong age is refused on the first step with a clear message', (tester) async {
    await pumpHealth(tester);
    await enter(tester, 'Age (years)', '150');
    await tapText(tester, 'Next');
    expect(find.text('Age should be between 1 and 120.'), findsOneWidget);
    expect(find.text('Step 1 of 4'), findsOneWidget);
  });

  testWidgets('the spec example goes through the steps and shows the BMI, overweight and the abdominal focus', (tester) async {
    await pumpHealth(tester);
    await enter(tester, 'Age (years)', '28');
    await tapText(tester, 'Next');
    await enter(tester, 'Height (cm)', '160');
    await enter(tester, 'Weight (kg)', '72');
    await tapText(tester, 'Next');
    await enter(tester, 'Waist (cm)', '95');
    await tapText(tester, 'Next');
    await tapText(tester, 'See my summary');

    expect(find.textContaining('Your BMI is 28.1'), findsOneWidget);
    expect(find.textContaining('overweight range'), findsOneWidget);
    await tapText(tester, 'See the details: focus areas, actions and targets');
    expect(find.textContaining('Abdominal health'), findsOneWidget);
  });

  testWidgets('feet, inches and pounds give the same BMI as metric', (tester) async {
    await pumpHealth(tester);
    await enter(tester, 'Age (years)', '30');
    await tapText(tester, 'Next');
    await tapText(tester, 'ft / in');
    await enter(tester, 'Feet', '5');
    await enter(tester, 'Inches', '7');
    await tapText(tester, 'lb');
    await enter(tester, 'Weight (lb)', '154.3');
    await tapText(tester, 'Next');
    await tapText(tester, 'Next');
    await tapText(tester, 'See my summary');
    // 5 ft 7 in and 154.3 lb is about 70 kg, a BMI of about 24.2.
    expect(find.textContaining('Your BMI is 24.2'), findsOneWidget);
  });

  testWidgets('saving a check shows the confirmation', (tester) async {
    await pumpHealth(tester);
    await enter(tester, 'Age (years)', '28');
    await tapText(tester, 'Next');
    await enter(tester, 'Height (cm)', '160');
    await enter(tester, 'Weight (kg)', '72');
    await tapText(tester, 'Next');
    await tapText(tester, 'Next');
    await tapText(tester, 'See my summary');
    await tester.scrollUntilVisible(find.text('Save this check on this phone'), 300, scrollable: find.byType(Scrollable).last);
    await tester.ensureVisible(find.text('Save this check on this phone'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save this check on this phone'));
    await tester.pumpAndSettle();
    expect(find.text('Save this check on this phone'), findsNothing, reason: 'the summary closes after saving');
    expect(find.text('Step 4 of 4'), findsOneWidget);
  });
}
