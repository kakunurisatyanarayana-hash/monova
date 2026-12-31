import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/health_history.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/health/weight_chart.dart';

HealthEntry at(String id, DateTime t, double kg) => HealthEntry(
      id: id, savedAt: t, age: 30, male: true, heightCm: 170, weightKg: kg, activity: 'light', bmi: kg / 2.89,
    );

void main() {
  testWidgets('with fewer than two checks the chart shows a note, not a drawing', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: MonovaTheme.build(Brightness.light),
      home: Scaffold(body: WeightChart(entries: [at('a', DateTime.utc(2026, 1, 1), 72)])),
    ));
    expect(find.textContaining('after two saved checks'), findsOneWidget);
    expect(find.descendant(of: find.byType(WeightChart), matching: find.byType(CustomPaint)), findsNothing);
  });

  testWidgets('with several checks the chart draws, even when the weight never changes', (tester) async {
    final same = [at('a', DateTime.utc(2026, 1, 1), 72), at('b', DateTime.utc(2026, 2, 1), 72)];
    await tester.pumpWidget(MaterialApp(
      theme: MonovaTheme.build(Brightness.light),
      home: Scaffold(body: WeightChart(entries: same)),
    ));
    expect(tester.takeException(), isNull);
    expect(find.byType(CustomPaint), findsWidgets);
  });
}
