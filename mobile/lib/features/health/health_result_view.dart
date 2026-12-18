import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../core/fatigue_assessment.dart';
import '../../core/health_assessment.dart';
import '../../core/health_history.dart';
import '../../core/health_measures.dart';
import '../../core/health_plan.dart';
import '../../core/health_report.dart';
import '../../core/health_summary.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/db/outbox_repository.dart' show newEventId;
import 'body_figure.dart';
import 'bmi_gauge.dart';
import 'health_visuals.dart';
import '../../core/i18n.dart';

/// The result on one screen: a summary strip, a Now vs Goal panel, and four tabs. Returns true when a check is saved.
class HealthResultScreen extends StatefulWidget {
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
  final String? editingId;

  @override
  State<HealthResultScreen> createState() => _HealthResultScreenState();
}

class _HealthResultScreenState extends State<HealthResultScreen> {
  late double _goalKg;
  final _done = <int>{};

  @override
  void initState() {
    super.initState();
    // A sensible starting goal: the middle of the healthy range, or the current weight when already healthy.
    final healthy = healthyWeightRange(widget.input.heightCm);
    final mid = (healthy.minKg + healthy.maxKg) / 2;
    _goalKg = widget.input.weightKg > healthy.maxKg ? mid : widget.input.weightKg;
  }

  HealthInput get input => widget.input;

  Future<void> _save() async {
    final entry = HealthEntry(
      id: widget.editingId ?? newEventId(),
      savedAt: DateTime.now(),
      age: input.age,
      male: input.male,
      heightCm: input.heightCm,
      weightKg: input.weightKg,
      activity: input.activity.name,
      bmi: widget.summary.bmi ?? 0,
      waistCm: input.waistCm,
      hipCm: input.hipCm,
      fatigueScore: widget.fatigue?.score,
    );
    await HealthHistory().save(entry);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _report() async {
    final bytes = await buildHealthReport(
      input: input,
      summary: widget.summary,
      fatigue: widget.fatigue,
      areas: widget.areas,
      date: DateTime.now(),
    );
    await Printing.sharePdf(bytes: bytes, filename: 'monova-health-report.pdf');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final bmi = widget.summary.bmi ?? 0;
    final adult = input.age >= 18;
    final category = adult ? categoryOf(bmi) : null;
    final healthy = healthyWeightRange(input.heightCm);
    final ideas = exerciseIdeas(category: category, activity: input.activity, areas: widget.areas, fatigue: widget.fatigue?.level, isAdult: adult);
    final plan = goalPlan(heightCm: input.heightCm, weightKg: input.weightKg, goalKg: _goalKg);
    final alert = widget.warningSigns.isNotEmpty ? emergencyMessage : widget.summary.urgentNote;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(title: MonovaPageTitle(tr('health_result_title'))),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: _report,
                    icon: const Icon(Icons.picture_as_pdf_rounded),
                    label: Text(tr('health_report')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: _save,
                    icon: const Icon(Icons.save_alt_rounded),
                    label: Text(widget.editingId == null ? tr('health_save_phone') : tr('health_save_changes')),
                  ),
                ),
              ],
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            if (alert != null) ...[
              _alert(c, alert),
              const SizedBox(height: 12),
            ],
            _glance(c, bmi, category, healthy),
            const SizedBox(height: 12),
            _nowVsGoal(c, plan, healthy),
            const SizedBox(height: 12),
            Material(
              color: c.glassFill,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: c.border)),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  TabBar(
                    labelColor: c.accentStart,
                    unselectedLabelColor: c.muted,
                    indicatorColor: c.accentStart,
                    tabs: [
                      Tab(icon: const Icon(Icons.fitness_center_rounded), text: tr('health_tab_exercise')),
                      Tab(icon: const Icon(Icons.accessibility_new_rounded), text: tr('health_tab_body')),
                      Tab(icon: const Icon(Icons.restaurant_rounded), text: tr('health_tab_food')),
                      Tab(icon: const Icon(Icons.flag_rounded), text: tr('health_tab_goals')),
                    ],
                  ),
                  SizedBox(
                    height: 560,
                    child: TabBarView(
                      children: [
                        _exerciseTab(c, ideas),
                        _bodyTab(c),
                        _foodTab(c, category),
                        _goalsTab(c),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              tr('health_small_steps'),
              style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 6),
            Text(disclaimer, style: TextStyle(color: c.muted, fontSize: 11, height: 1.4)),
            ],
          ),
        ),
      ),
    );
  }

  /// Four key numbers side by side, so the answer is visible without scrolling.
  Widget _glance(MonovaColors c, double bmi, BmiCategory? category, ({double minKg, double maxKg}) healthy) {
    final color = category == null ? c.accentStart : categoryColor(category);
    final energy = widget.fatigue == null ? tr('health_not_checked') : fatigueLevelLabel(widget.fatigue!.level);
    return MonovaCard(
      gradient: c.hero,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              _kpi(c, 'BMI', bmi == 0 ? '-' : bmi.toStringAsFixed(1), c.onAccent),
              _kpi(c, tr('health_kpi_category'), widget.summary.whoLabel, c.onAccent, small: true),
              _kpi(c, tr('health_kpi_healthy'), '${healthy.minKg.toStringAsFixed(0)}-${healthy.maxKg.toStringAsFixed(0)} kg', c.onAccent, small: true),
              _kpi(c, tr('health_kpi_energy'), energy, c.onAccent, small: true),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(14)),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Column(
              children: [
                BmiGauge(bmi: bmi),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [for (final t in ['15', '18.5', '25', '30', '40']) Text(t, style: TextStyle(color: c.muted, fontSize: 11))],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(widget.summary.headline, textAlign: TextAlign.center, style: TextStyle(color: color == c.accentStart ? c.onAccent : c.onAccent, height: 1.35)),
        ],
      ),
    );
  }

  Widget _kpi(MonovaColors c, String label, String value, Color ink, {bool small = false}) => Expanded(
        child: Column(
          children: [
            Text(label, style: TextStyle(color: ink.withValues(alpha: 0.8), fontSize: 12)),
            const SizedBox(height: 4),
            Text(
              value,
              textAlign: TextAlign.center,
              style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: small ? 13 : 26),
            ),
          ],
        ),
      );

  /// Two panels side by side. The slider on the right changes the goal and shows what it would take.
  Widget _nowVsGoal(MonovaColors c, GoalPlan plan, ({double minKg, double maxKg}) healthy) {
    final weeksText = plan.weeksFast == 0
        ? tr('health_goal_nochange')
        : plan.kgToChange > 0
            ? trf('health_goal_loss', {'a': plan.weeksFast, 'b': plan.weeksSlow})
            : trf('health_goal_gain', {'a': plan.weeksFast, 'b': plan.weeksSlow});
    return MonovaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('health_now_vs_goal'), style: TextStyle(color: c.ink, fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _panel(c, tr('health_now'), input.weightKg, plan.bmiNow, plan.categoryNow, c.muted)),
              const SizedBox(width: 10),
              Expanded(child: _panel(c, tr('health_goal'), _goalKg, plan.bmiGoal, plan.categoryGoal, c.accentStart)),
            ],
          ),
          const SizedBox(height: 8),
          Slider(
            value: _goalKg.clamp(30, 150).toDouble(),
            min: 30,
            max: 150,
            divisions: 240,
            label: '${_goalKg.toStringAsFixed(1)} kg',
            onChanged: (v) => setState(() => _goalKg = v),
          ),
          Text(
            trf('health_healthy_range', {'min': healthy.minKg.toStringAsFixed(0), 'max': healthy.maxKg.toStringAsFixed(0), 'weeks': weeksText}),
            style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _panel(MonovaColors c, String title, double kg, double bmi, BmiCategory cat, Color accent) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: 0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(color: accent, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('${kg.toStringAsFixed(1)} kg', style: TextStyle(color: c.ink, fontSize: 20, fontWeight: FontWeight.w800)),
            Text('BMI ${bmi.toStringAsFixed(1)}', style: TextStyle(color: c.ink, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(categoryLabel(cat), style: TextStyle(color: c.muted, fontSize: 12)),
          ],
        ),
      );

  Widget _exerciseTab(MonovaColors c, List<ExerciseIdea> ideas) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(tr('health_tick_finish'), style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 10),
          for (var i = 0; i < ideas.length; i++)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.trailing,
              value: _done.contains(i),
              onChanged: (v) => setState(() => v == true ? _done.add(i) : _done.remove(i)),
              secondary: Icon(ideas[i].icon, color: c.accentStart),
              title: Text(ideas[i].name, style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
              subtitle: Text('${ideas[i].how}\n${ideas[i].why}', style: TextStyle(color: c.muted, fontSize: 12, height: 1.35)),
              isThreeLine: true,
            ),
          const SizedBox(height: 6),
          Text(trf('health_done_of', {'n': _done.length, 'total': ideas.length}), style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
        ],
      );

  Widget _bodyTab(MonovaColors c) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(tr('health_areas_noticed'), style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 8),
          BodyFigure(selected: widget.areas, height: 240),
          const SizedBox(height: 8),
          if (widget.areas.isEmpty)
            Text(tr('health_no_areas'), style: TextStyle(color: c.muted))
          else
            for (final a in widget.areas) Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lightbulb_outline_rounded, size: 18, color: c.accentStart),
                  const SizedBox(width: 8),
                  Expanded(child: Text('$a: ${areaTip(a)}', style: TextStyle(color: c.ink, height: 1.35))),
                ],
              ),
            ),
        ],
      );

  Widget _foodTab(MonovaColors c, BmiCategory? category) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          for (final t in foodTips(category))
            _tile(c, Icons.restaurant_rounded, t),
          _tile(c, Icons.nights_stay_rounded, sleepTip),
          _tile(c, Icons.water_drop_outlined, waterTip),
        ],
      );

  Widget _goalsTab(MonovaColors c) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          for (final g in weeklyGoals(activity: input.activity, category: categoryOf(widget.summary.bmi ?? 0)))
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
          const Divider(),
          for (final t in widget.summary.targets) _tile(c, Icons.trending_up_rounded, t),
        ],
      );

  Widget _tile(MonovaColors c, IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: MonovaCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: c.accentStart, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: TextStyle(color: c.ink, height: 1.4))),
            ],
          ),
        ),
      );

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
}
