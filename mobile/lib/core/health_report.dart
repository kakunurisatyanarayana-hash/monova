import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'fatigue_assessment.dart';
import 'health_assessment.dart';
import 'health_measures.dart';
import 'health_plan.dart';
import 'health_summary.dart';

/// Builds a one-to-two page PDF health report. Plain characters only, so the default PDF font renders everything.
/// The report is made on this phone and shared by the user; nothing is uploaded.
Future<Uint8List> buildHealthReport({
  required HealthInput input,
  required HealthSummary summary,
  required FatigueResult? fatigue,
  required Set<String> areas,
  required DateTime date,
}) async {
  final bmi = summary.bmi ?? 0;
  final category = input.age >= 18 ? categoryOf(bmi) : null;
  final healthy = healthyWeightRange(input.heightCm);
  final ideas = exerciseIdeas(category: category, activity: input.activity, areas: areas, fatigue: fatigue?.level, isAdult: input.age >= 18);
  final waistHeight = input.waistCm == null ? null : waistToHeightRatio(waistCm: input.waistCm!, heightCm: input.heightCm);

  final doc = pw.Document();
  final accent = PdfColor.fromHex('#2EB872');
  final muted = PdfColor.fromHex('#6B7280');

  pw.Widget section(String title) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
        child: pw.Text(title, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: accent)),
      );

  pw.Widget row(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        child: pw.Row(children: [
          pw.Expanded(flex: 3, child: pw.Text(label, style: pw.TextStyle(color: muted))),
          pw.Expanded(flex: 5, child: pw.Text(value, style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
        ]),
      );

  pw.Widget bullet(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 4),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text('- ', style: pw.TextStyle(color: accent, fontWeight: pw.FontWeight.bold)),
          pw.Expanded(child: pw.Text(text)),
        ]),
      );

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(36),
    build: (context) => [
      pw.Text('MONOVA Health Check', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: accent)),
      pw.Text('Report date: ${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}', style: pw.TextStyle(color: muted)),
      section('Your numbers'),
      row('BMI', bmi == 0 ? '-' : bmi.toStringAsFixed(1)),
      row('Category (WHO)', summary.whoLabel),
      if (category != null) row('Category (Asian Indian bands)', summary.asianLabel),
      row('Age, sex', '${input.age} years, ${input.male == null ? 'not stated' : (input.male! ? 'male' : 'female')}'),
      row('Height', '${input.heightCm.toStringAsFixed(0)} cm'),
      row('Weight', '${input.weightKg.toStringAsFixed(1)} kg'),
      row('Healthy weight range', '${healthy.minKg.toStringAsFixed(0)} to ${healthy.maxKg.toStringAsFixed(0)} kg'),
      row('Activity', activityLabel(input.activity)),
      if (input.waistCm != null) row('Waist', '${input.waistCm!.toStringAsFixed(0)} cm'),
      if (waistHeight != null) row('Waist to height', waistHeight.toStringAsFixed(2)),
      if (input.hipCm != null) row('Hip', '${input.hipCm!.toStringAsFixed(0)} cm'),
      if (fatigue != null) row('Energy', '${fatigueLevelLabel(fatigue.level)} (score ${fatigue.score} of 15)'),
      section('Where you notice extra fat (your own notes)'),
      if (areas.isEmpty) pw.Text('No areas marked.') else for (final a in areas) bullet('$a: ${areaTip(a)}'),
      section('Exercise for you'),
      for (final e in ideas) bullet('${e.name} - ${e.how}. ${e.why}'),
      section('Eat well'),
      for (final t in foodTips(category)) bullet(t),
      section('Sleep and water'),
      bullet(sleepTip),
      bullet(waterTip),
      section('This week\'s goals'),
      for (final g in weeklyGoals(activity: input.activity, category: category)) bullet('${g.label}: ${g.target} ${g.unit}'),
      pw.SizedBox(height: 16),
      pw.Text(
        'This report is general information, not a medical diagnosis. BMI does not measure body fat or show where it is stored. '
        'Talk to a doctor before starting a new diet or exercise plan, especially if you are pregnant, have a health condition, or are under 18.',
        style: pw.TextStyle(fontSize: 9, color: muted),
      ),
    ],
  ));
  return doc.save();
}
