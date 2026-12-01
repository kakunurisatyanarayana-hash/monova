import 'package:flutter/material.dart';

import '../../core/fatigue_assessment.dart';
import '../../core/health_assessment.dart';
import '../../core/health_assessment.dart';
import '../../core/health_history.dart';
import '../../core/health_summary.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'bmi_gauge.dart';
import '../../data/db/outbox_repository.dart' show newEventId;

/// The personal summary for one assessment. Its own page, so it always opens at the top.
/// Returns true to the caller when a check has been saved.
class HealthResultScreen extends StatelessWidget {
  const HealthResultScreen({
    super.key,
    required this.input,
    required this.summary,
    required this.fatigue,
    required this.warningSigns,
    required this.areas,
    this.editingId,
  });

  final HealthInput input;
  final HealthSummary summary;
  final FatigueResult? fatigue;
  final Set<String> warningSigns;
  final Set<String> areas;

  /// The id of the saved check being edited, or null for a new check.
  final String? editingId;

  Future<void> _save(BuildContext context) async {
    final entry = HealthEntry(
      id: editingId ?? newEventId(),
      savedAt: DateTime.now(),
      age: input.age,
      male: input.male,
      heightCm: input.heightCm,
      weightKg: input.weightKg,
      activity: input.activity.name,
      bmi: summary.bmi ?? 0,
      waistCm: input.waistCm,
      hipCm: input.hipCm,
      fatigueScore: fatigue?.score,
    );
    await HealthHistory().save(entry);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved on this phone.')));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final lines = encouragementLines(input, summary.bmi ?? 0);
    return Scaffold(
      appBar: AppBar(title: const Text('Your health summary')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          if (warningSigns.isNotEmpty) ...[
            MonovaCard(
              padding: const EdgeInsets.all(14),
              child: Text(emergencyMessage, style: TextStyle(color: c.expense, fontWeight: FontWeight.w700, height: 1.4)),
            ),
            const SizedBox(height: 10),
          ],
          MonovaCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Your BMI', textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(
                  summary.bmi == null ? '-' : summary.bmi!.toStringAsFixed(1),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.ink, fontSize: 48, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Align(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: categoryColor(categoryOf(summary.bmi ?? 0)).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(summary.whoLabel, style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(height: 14),
                BmiGauge(bmi: summary.bmi ?? 0),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final t in ['15', '18.5', '25', '30', '40']) Text(t, style: TextStyle(color: c.muted, fontSize: 11)),
                  ],
                ),
                const SizedBox(height: 14),
                Text(summary.headline, style: TextStyle(color: c.ink, fontWeight: FontWeight.w600, height: 1.4)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          for (final l in lines) ...[
            MonovaCard(padding: const EdgeInsets.all(14), child: Text(l, style: TextStyle(color: c.ink, height: 1.4))),
            const SizedBox(height: 8),
          ],
          const SectionTitle('A. Your current health status'),
          const SizedBox(height: 8),
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line(c, 'BMI', summary.bmi == null ? '-' : summary.bmi!.toStringAsFixed(1)),
                _line(c, 'Weight category (WHO)', summary.whoLabel),
                _line(c, 'Category for Asian populations', summary.asianLabel),
                _line(c, 'Healthy weight range', summary.healthyRangeText),
                _line(c, 'Your weight', summary.differenceText),
                if (summary.waistToHeightText != null) _line(c, 'Waist', summary.waistToHeightText!),
                if (summary.waistToHipText != null) _line(c, 'Hip', summary.waistToHipText!),
                _line(c, 'Activity level', activityLabel(input.activity)),
                if (fatigue != null) _line(c, 'Energy', '${fatigueLevelLabel(fatigue!.level)} (score ${fatigue!.score} of 15)'),
                if (fatigue != null) _line(c, 'Energy score', 'A simple self-check written for this app, not a validated medical test.'),
                if (areas.isNotEmpty) _line(c, 'Areas you noticed (your notes, not measured)', areas.join(', ')),
              ],
            ),
          ),
          if (summary.urgentNote != null) ...[
            const SizedBox(height: 10),
            MonovaCard(padding: const EdgeInsets.all(14), child: Text(summary.urgentNote!, style: TextStyle(color: c.expense, height: 1.4))),
          ],
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text('See the details: focus areas, actions and targets', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
            childrenPadding: const EdgeInsets.only(top: 4),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
          const SizedBox(height: 14),
          const SectionTitle('B. Areas to focus on'),
          const SizedBox(height: 8),
          for (final f in summary.focusAreas) _bullet(c, f),
          const SizedBox(height: 14),
          const SectionTitle('C. Your recommended actions'),
          const SizedBox(height: 8),
          for (final a in summary.actions) _bullet(c, a),
          const SizedBox(height: 14),
          const SectionTitle('D. Your progress target'),
          const SizedBox(height: 8),
          for (final t in summary.targets) _bullet(c, t),
          ]),
          const SizedBox(height: 14),
          MonovaCard(padding: const EdgeInsets.all(14), child: Text(disclaimer, style: TextStyle(color: c.muted, fontSize: 12, height: 1.4))),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () => _save(context),
            child: Text(editingId == null ? 'Save this check on this phone' : 'Save changes'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Change my answers')),
        ],
      ),
    );
  }

  Widget _line(MonovaColors c, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: c.muted, fontSize: 12)),
            Text(value, style: TextStyle(color: c.ink, fontWeight: FontWeight.w600, height: 1.35)),
          ],
        ),
      );

  Widget _bullet(MonovaColors c, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.check_circle_outline, size: 18, color: c.accentStart),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: TextStyle(color: c.ink, height: 1.4))),
          ],
        ),
      );
}
