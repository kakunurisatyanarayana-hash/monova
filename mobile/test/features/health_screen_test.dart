import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/health_history.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/health/body_figure.dart';
import 'package:monova_app/features/health/health_screen.dart';

Future<void> pumpHealth(WidgetTester tester) async {
  await tester.pumpWidget(MaterialApp(
    theme: MonovaTheme.build(Brightness.light),
    home: const HealthScreen(),
  ));
  await tester.pumpAndSettle();
}

/// Scrolls the page to the text, then taps it.
Future<void> seeText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).first);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final target = find.text(text).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target, warnIfMissed: false);
  await tester.pumpAndSettle();
}

/// Where each area sits on the figure's own 200 by 420 drawing.
const _centres = {
  'Chest': Offset(100, 121),
  'Arms': Offset(40, 160),
  'Belly': Offset(100, 183),
  'Hips': Offset(100, 238),
  'Thighs': Offset(82, 304),
};

/// Taps the figure at the given area.
Future<void> tapFigure(WidgetTester tester, String area) async {
  final detector = find.descendant(of: find.byType(BodyFigure), matching: find.byType(GestureDetector));
  await tester.ensureVisible(detector);
  await tester.pumpAndSettle();
  await tester.tapAt(tester.getTopLeft(detector) + _centres[area]! * (300 / 420));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    HealthHistory.testStorage = MemoryHealthStorage();
  });

  testWidgets('the whole check is on one page: sex, age, height, weight and activity are visible', (tester) async {
    await pumpHealth(tester);
    expect(find.text('Sex'), findsOneWidget);
    expect(find.text('Age'), findsOneWidget);
    expect(find.text('Height'), findsOneWidget);
    await seeText(tester, 'Weight');
    expect(find.text('Weight'), findsOneWidget);
    await seeText(tester, 'How active are you?');
    expect(find.text('How active are you?'), findsOneWidget);
    expect(find.text('Show my result'), findsOneWidget);
    expect(find.textContaining('Step '), findsNothing);
  });

  testWidgets('the default values give a BMI and the result page shows it', (tester) async {
    await pumpHealth(tester);
    await tapText(tester, 'Show my result');
    // 65 kg at 168 cm is a BMI of 23.0.
    expect(find.text('23.0'), findsOneWidget);
    expect(find.text('Healthy weight'), findsWidgets);
  });

  testWidgets('feet and inches replace the height slider with two pick lists', (tester) async {
    await pumpHealth(tester);
    await tapText(tester, 'ft / in');
    await seeText(tester, 'Feet');
    expect(find.text('Feet'), findsOneWidget);
    expect(find.text('Inches'), findsOneWidget);
  });

  testWidgets('a marked area shows on the body map and gets its own tip on the result', (tester) async {
    await pumpHealth(tester);
    await tapText(tester, 'Waist, hips and where you notice fat');
    await tapFigure(tester, 'Belly');
    await tapText(tester, 'Show my result');
    expect(find.textContaining('Belly fat responds'), findsOneWidget);
    expect(find.text('Where you notice extra fat'), findsOneWidget);
  });

  testWidgets('a tired energy answer shows the energy ring on the result', (tester) async {
    await pumpHealth(tester);
    await tapText(tester, 'How are you feeling? (energy)');
    await tapText(tester, 'Tired');
    await tapText(tester, 'Show my result');
    expect(find.text('Moderate fatigue'), findsOneWidget);
  });

  testWidgets('a ticked urgent sign shows the emergency message first', (tester) async {
    await pumpHealth(tester);
    await tapText(tester, 'How are you feeling? (energy)');
    await tapText(tester, 'Chest pain or pressure');
    await tapText(tester, 'Show my result');
    expect(find.textContaining('112'), findsOneWidget);
  });

  testWidgets('saving from the result returns to the page', (tester) async {
    await pumpHealth(tester);
    await tapText(tester, 'Show my result');
    await tester.tap(find.text('Save on this phone'));
    await tester.pumpAndSettle();
    expect(find.text('Show my result'), findsOneWidget);
  });
}
