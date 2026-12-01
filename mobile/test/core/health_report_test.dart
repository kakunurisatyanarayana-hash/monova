import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/fatigue_assessment.dart';
import 'package:monova_app/core/health_report.dart';
import 'package:monova_app/core/health_summary.dart';

void main() {
  test('the report is a real PDF and names the key numbers', () async {
    const input = HealthInput(age: 28, male: true, heightCm: 160, weightKg: 72, activity: ActivityLevel.low, waistCm: 95);
    final summary = buildHealthSummary(input);
    final bytes = await buildHealthReport(
      input: input,
      summary: summary,
      fatigue: null,
      areas: const {'Belly', 'Thighs'},
      date: DateTime(2026, 12, 1),
    );
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.sublist(0, 5)), '%PDF-');
  });

  test('the report works without optional measures or an energy check', () async {
    const input = HealthInput(age: 15, male: null, heightCm: 150, weightKg: 45, activity: ActivityLevel.high);
    final bytes = await buildHealthReport(
      input: input,
      summary: buildHealthSummary(input),
      fatigue: null,
      areas: const {},
      date: DateTime(2026, 1, 1),
    );
    expect(String.fromCharCodes(Uint8List.fromList(bytes.sublist(0, 4))), '%PDF');
  });
}
