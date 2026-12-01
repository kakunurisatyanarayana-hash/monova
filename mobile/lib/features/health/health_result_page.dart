import 'package:flutter/material.dart';

import '../../core/fatigue_assessment.dart';
import '../../core/health_assessment.dart';
import '../../core/health_history.dart';
import '../../core/health_measures.dart';
import '../../core/health_plan.dart';
import '../../core/health_summary.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/db/outbox_repository.dart' show newEventId;
import 'bmi_gauge.dart';
import 'health_visuals.dart';

/// The visual result: BMI, body map, bars, exercise cards and goals. Returns true to the caller when a check is saved.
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
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final bmi = summary.bmi ?? 0;
    final category = input.age >= 18 ? categoryOf(bmi) : null;
    final healthy = healthyWeightRange(input.heightCm);
    final ideas = exerciseIdeas(
      category: category,
      activity: input.activity,
      areas: areas,
      fatigue: fatigue?.level,
      isAdult: input.age >= 18,
    );
    final waistHeight = input.waistCm == null ? null : waistToHeightRatio(waistCm: input.waistCm!, heightCm: input.heightCm);

    return Scaffold(
      appBar: AppBar(title: const Text('Your result')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: () => _save(context),
            icon: const Icon(Icons.save_alt_rounded),
            label: Text(editingId == null ? 'Save on this phone' : 'Save changes'),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          if (warningSigns.isNotEmpty) ...[
            _alert(c, emergencyMessage),
            const SizedBox(height: 12),
          ] else if (summary.urgentNote != null) ...[
            _alert(c, summary.urgentNote!),
            const SizedBox(height: 12),
          ],
          _bmiHero(c, bmi, category),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _tile(c, 'Healthy weight', Icons.monitor_weight_outlined, [
                BarMeter(value: input.weightKg, min: healthy.minKg - 15, max: healthy.maxKg + 15, goodFrom: healthy.minKg, goodTo: healthy.maxKg),
                const SizedBox(height: 6),
                Text('You ${input.weightKg.toStringAsFixed(1)} kg', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
                Text('Healthy ${healthy.minKg.toStringAsFixed(0)} to ${healthy.maxKg.toStringAsFixed(0)} kg', style: TextStyle(color: c.muted, fontSize: 12)),
              ])),
              const SizedBox(width: 10),
              Expanded(
                child: fatigue == null
                    ? _tile(c, 'Energy', Icons.bolt_rounded, [Text('Not checked', style: TextStyle(color: c.muted))])
                    : _tile(c, 'Energy', Icons.bolt_rounded, [
                        Center(
                          child: ScoreRing(
                            fraction: 1 - fatigue!.score / 15,
                            center: '${fatigue!.score}/15',
                            label: fatigueLevelLabel(fatigue!.level),
                            color: fatigue!.level == FatigueLevel.good ? const Color(0xFF2EB872) : const Color(0xFFF2994A),
                          ),
                        ),
                      ]),
              ),
            ],
          ),
          if (waistHeight != null) ...[
            const SizedBox(height: 10),
            _tile(c, 'Waist to height', Icons.straighten_rounded, [
              BarMeter(value: waistHeight, min: 0.3, max: 0.7, goodFrom: 0.3, goodTo: 0.5),
              const SizedBox(height: 6),
              Text('${waistHeight.toStringAsFixed(2)}  (aim below 0.50)', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
              Text(waistNote(waistHeight) ?? '', style: TextStyle(color: c.muted, fontSize: 12, height: 1.35)),
            ]),
          ],
          const SizedBox(height: 14),
          _section(c, 'Where you notice extra fat'),
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                if (areas.isEmpty)
                  Text('You did not mark any areas. That is fine.', style: TextStyle(color: c.muted))
                else ...[
                  BodyMapPicker(selected: areas, onToggle: (_) {}),
                  const SizedBox(height: 12),
                  for (final a in areas)
                    _tip(c, Icons.lightbulb_outline_rounded, a, areaTip(a)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          _section(c, 'Exercise for you'),
          for (final e in ideas) _exerciseCard(c, e),
          const SizedBox(height: 14),
          _section(c, 'Eat well'),
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                for (final t in foodTips(category)) _tip(c, Icons.restaurant_rounded, '', t),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _tile(c, 'Sleep', Icons.nights_stay_rounded, [Text(sleepTip, style: TextStyle(color: c.ink, height: 1.35, fontSize: 13))])),
              const SizedBox(width: 10),
              Expanded(child: _tile(c, 'Water', Icons.water_drop_outlined, [Text(waterTip, style: TextStyle(color: c.ink, height: 1.35, fontSize: 13))])),
            ],
          ),
          const SizedBox(height: 14),
          _section(c, 'This week’s goals'),
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                for (final g in weeklyGoals(activity: input.activity, category: category))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Icon(Icons.flag_outlined, color: c.accentStart, size: 18),
                        const SizedBox(width: 10),
                        Expanded(child: Text(g.label, style: TextStyle(color: c.ink))),
                        Text('${g.target} ${g.unit}', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Small steps, every week. Losing weight is slow and uneven, and fat does not come off one area first.',
            style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 8),
          Text(disclaimer, style: TextStyle(color: c.muted, fontSize: 11, height: 1.4)),
          ],
        ),
      ),
    );
  }

  Widget _bmiHero(MonovaColors c, double bmi, BmiCategory? category) {
    final color = category == null ? c.accentStart : categoryColor(category);
    return MonovaCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Your BMI', textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
          Text(bmi == 0 ? '-' : bmi.toStringAsFixed(1), textAlign: TextAlign.center, style: TextStyle(color: c.ink, fontSize: 52, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(20)),
              child: Text(summary.whoLabel, style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 14),
          BmiGauge(bmi: bmi),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (final t in ['15', '18.5', '25', '30', '40']) Text(t, style: TextStyle(color: c.muted, fontSize: 11))],
          ),
          if (!summary.isAdult) ...[
            const SizedBox(height: 10),
            Text(summary.headline, style: TextStyle(color: c.ink, height: 1.4)),
          ],
        ],
      ),
    );
  }

  Widget _alert(MonovaColors c, String text) => MonovaCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: c.expense),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: TextStyle(color: c.expense, fontWeight: FontWeight.w700, height: 1.4))),
          ],
        ),
      );

  Widget _section(MonovaColors c, String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(title, style: TextStyle(color: c.ink, fontSize: 17, fontWeight: FontWeight.w800)),
      );

  Widget _tile(MonovaColors c, String title, IconData icon, List<Widget> children) => MonovaCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: c.accentStart, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(title, style: TextStyle(color: c.ink, fontWeight: FontWeight.w700))),
              ],
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      );

  Widget _tip(MonovaColors c, IconData icon, String head, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: c.accentStart),
            const SizedBox(width: 10),
            Expanded(
              child: head.isEmpty
                  ? Text(text, style: TextStyle(color: c.ink, height: 1.35))
                  : Text.rich(TextSpan(children: [
                      TextSpan(text: '$head: ', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
                      TextSpan(text: text, style: TextStyle(color: c.ink, height: 1.35)),
                    ])),
            ),
          ],
        ),
      );

  Widget _exerciseCard(MonovaColors c, ExerciseIdea e) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: MonovaCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: c.accentStart.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
                child: Icon(e.icon, color: c.accentStart),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.name, style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(e.how, style: TextStyle(color: c.accentStart, fontWeight: FontWeight.w600, fontSize: 13)),
                    const SizedBox(height: 2),
                    Text(e.why, style: TextStyle(color: c.muted, fontSize: 12, height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
