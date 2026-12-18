import 'package:flutter/material.dart';

import '../../core/fatigue_assessment.dart';
import '../../core/health_history.dart';
import '../../core/health_assessment.dart';
import '../../core/health_measures.dart';
import '../../core/health_plan.dart';
import '../../core/health_summary.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'health_result_view.dart';
import 'health_visuals.dart';
import 'body_figure.dart';
import 'weight_chart.dart';

/// One screen, all choices visible. Tap to choose, slide to set, and open the optional parts only if you want them.
/// Everything stays on this phone.
class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key, this.editing});

  /// A saved check to edit. Saving then replaces that entry.
  final HealthEntry? editing;

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  bool? _male;
  double _age = 25;
  bool _feetInches = false;
  double _heightCm = 168;
  int _feet = 5;
  int _inches = 6;
  bool _pounds = false;
  double _weightKg = 65;
  ActivityLevel _activity = ActivityLevel.light;

  bool _useWaist = false;
  double _waistCm = 85;
  bool _useHip = false;
  double _hipCm = 95;
  final _areas = <String>{};

  int? _mood; // 0 great, 1 okay, 2 tired, 3 very tired. Null when skipped.
  double _sleep = 7;
  double _weeks = 0;
  final _signs = <String>{};

  List<HealthEntry> _history = const [];

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      _male = e.male;
      _age = e.age.toDouble().clamp(5, 90);
      _heightCm = e.heightCm.clamp(120, 220);
      _weightKg = e.weightKg.clamp(30, 150);
      _activity = ActivityLevel.values.firstWhere((a) => a.name == e.activity, orElse: () => ActivityLevel.light);
      if (e.waistCm != null) {
        _useWaist = true;
        _waistCm = e.waistCm!.clamp(50, 140);
      }
      if (e.hipCm != null) {
        _useHip = true;
        _hipCm = e.hipCm!.clamp(60, 150);
      }
    }
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final list = await HealthHistory().load();
    if (mounted) setState(() => _history = list);
  }

  double get _heightValue => _feetInches ? feetInchesToCm(feet: _feet, inches: _inches.toDouble()) : _heightCm;

  double get _weightDisplay => _pounds ? kgToPounds(_weightKg) : _weightKg;

  int get _exerciseDays => switch (_activity) {
        ActivityLevel.low => 0,
        ActivityLevel.light => 1,
        ActivityLevel.moderate => 3,
        ActivityLevel.high => 5,
      };

  int get _dailyActivity => switch (_activity) {
        ActivityLevel.low => 2,
        ActivityLevel.light => 1,
        _ => 0,
      };

  HealthInput _input() {
    FatigueResult? fatigue;
    final mood = _mood;
    if (mood != null) {
      fatigue = assessFatigue(FatigueAnswers(
        energyThroughDay: mood,
        tiredOnWaking: mood,
        tiredInNormalActivity: mood,
        sleepHours: _sleep,
        exerciseDaysPerWeek: _exerciseDays,
        dailyActivity: _dailyActivity,
        weeksWithFatigue: _weeks.round(),
      ));
    }
    return HealthInput(
      age: _age.round(),
      male: _male,
      heightCm: _heightValue,
      weightKg: _weightKg,
      activity: _activity,
      waistCm: _useWaist ? _waistCm : null,
      hipCm: _useHip ? _hipCm : null,
      fatigue: fatigue,
    );
  }

  Future<void> _showResult() async {
    final input = _input();
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => HealthResultScreen(
        input: input,
        summary: buildHealthSummary(input),
        fatigue: input.fatigue,
        warningSigns: _signs,
        areas: _areas,
        editingId: widget.editing?.id,
      ),
    ));
    if (saved == true) await _loadHistory();
  }

  Future<void> _delete(HealthEntry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('health_delete_title')),
        content: Text(tr('health_delete_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('common_delete'))),
        ],
      ),
    );
    if (ok != true) return;
    await HealthHistory().delete(e.id);
    await _loadHistory();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(widget.editing == null ? tr('health_title') : tr('health_title_edit'))),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
            onPressed: _showResult,
            icon: const Icon(Icons.insights_rounded),
            label: Text(tr('health_show_result'), style: const TextStyle(fontSize: 16)),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          _hero(c),
          const SizedBox(height: 12),
          _sexCard(c),
          const SizedBox(height: 12),
          _ageCard(c),
          const SizedBox(height: 12),
          _heightCard(c),
          const SizedBox(height: 12),
          _weightCard(c),
          const SizedBox(height: 12),
          _activityCard(c),
          const SizedBox(height: 12),
          _optionalMeasures(c),
          const SizedBox(height: 12),
          _optionalEnergy(c),
          if (_history.isNotEmpty) ...[
            const SizedBox(height: 12),
            _historyCard(c),
          ],
          ],
        ),
      ),
    );
  }

  Widget _hero(MonovaColors c) {
    final h = _heightValue / 100;
    final bmi = h > 0 ? _weightKg / (h * h) : 0.0;
    final cat = categoryOf(bmi);
    return MonovaCard(
      gradient: c.hero,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('health_bmi_now'), style: TextStyle(color: c.onAccent.withValues(alpha: 0.85), fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(bmi.toStringAsFixed(1), style: TextStyle(color: c.onAccent, fontSize: 44, fontWeight: FontWeight.w800, height: 1.1)),
                Text(categoryLabel(cat), style: TextStyle(color: c.onAccent, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          Flexible(child: Text(tr('health_tap_slide'), textAlign: TextAlign.right, style: TextStyle(color: c.onAccent.withValues(alpha: 0.9), height: 1.35))),
        ],
      ),
    );
  }

  Widget _sexCard(MonovaColors c) => _card(c, tr('health_sex'), Icons.person_outline_rounded, [
        Row(
          children: [
            Expanded(child: _bigChoice(c, tr('health_male'), Icons.male_rounded, _male == true, () => setState(() => _male = true))),
            const SizedBox(width: 10),
            Expanded(child: _bigChoice(c, tr('health_female'), Icons.female_rounded, _male == false, () => setState(() => _male = false))),
          ],
        ),
      ]);

  Widget _ageCard(MonovaColors c) => _card(c, tr('health_age'), Icons.cake_outlined, [
        _sliderRow(c, '${_age.round()}', tr('health_years'), _age, 5, 90, (v) => setState(() => _age = v)),
      ]);

  Widget _heightCard(MonovaColors c) => _card(c, tr('health_height'), Icons.height_rounded, [
        SegmentedButton<bool>(
          segments: const [ButtonSegment(value: false, label: Text('cm')), ButtonSegment(value: true, label: Text('ft / in'))],
          selected: {_feetInches},
          onSelectionChanged: (s) => setState(() => _feetInches = s.first),
        ),
        const SizedBox(height: 10),
        if (_feetInches)
          Row(
            children: [
              Expanded(
                child: _dropdown<int>(c, tr('health_feet'), _feet, [for (var f = 4; f <= 7; f++) f], (v) => setState(() => _feet = v), suffix: 'ft'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _dropdown<int>(c, tr('health_inches'), _inches, [for (var i = 0; i <= 11; i++) i], (v) => setState(() => _inches = v), suffix: 'in'),
              ),
            ],
          )
        else
          _sliderRow(c, _heightCm.round().toString(), 'cm', _heightCm, 130, 210, (v) => setState(() => _heightCm = v)),
      ]);

  Widget _weightCard(MonovaColors c) => _card(c, tr('health_weight'), Icons.monitor_weight_outlined, [
        SegmentedButton<bool>(
          segments: const [ButtonSegment(value: false, label: Text('kg')), ButtonSegment(value: true, label: Text('lb'))],
          selected: {_pounds},
          onSelectionChanged: (s) => setState(() => _pounds = s.first),
        ),
        const SizedBox(height: 10),
        _sliderRow(
          c,
          _weightDisplay.round().toString(),
          _pounds ? 'lb' : 'kg',
          _weightDisplay,
          _pounds ? 66 : 30,
          _pounds ? 330 : 150,
          (v) => setState(() => _weightKg = _pounds ? poundsToKg(v) : v),
        ),
      ]);

  Widget _activityCard(MonovaColors c) => _card(c, tr('health_how_active'), Icons.directions_walk_rounded, [
        LayoutBuilder(builder: (context, constraints) => Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final a in ActivityLevel.values)
              SizedBox(
                width: (constraints.maxWidth - 10) / 2,
                child: _bigChoice(c, _activityShort(a), _activityIcon(a), _activity == a, () => setState(() => _activity = a)),
              ),
          ],
        )),
      ]);

  Widget _optionalMeasures(MonovaColors c) => _optional(
        c,
        tr('health_measures_title'),
        Icons.accessibility_new_rounded,
        [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('health_know_waist')),
            value: _useWaist,
            onChanged: (v) => setState(() => _useWaist = v),
          ),
          if (_useWaist) _sliderRow(c, _waistCm.round().toString(), 'cm', _waistCm, 50, 140, (v) => setState(() => _waistCm = v)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('health_know_hips')),
            value: _useHip,
            onChanged: (v) => setState(() => _useHip = v),
          ),
          if (_useHip) _sliderRow(c, _hipCm.round().toString(), 'cm', _hipCm, 60, 150, (v) => setState(() => _hipCm = v)),
          const SizedBox(height: 8),
          Text(tr('health_tap_fat'), style: TextStyle(color: c.muted, fontSize: 13)),
          const SizedBox(height: 10),
          BodyFigure(
            selected: _areas,
            onToggle: (a) => setState(() => _areas.contains(a) ? _areas.remove(a) : _areas.add(a)),
          ),
        ],
      );

  Widget _optionalEnergy(MonovaColors c) => _optional(
        c,
        tr('health_energy_title'),
        Icons.bolt_rounded,
        [
          Text(tr('health_energy_hint'), style: TextStyle(color: c.muted, fontSize: 13)),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final (i, label, icon) in [
                (0, tr('health_mood_great'), Icons.sentiment_very_satisfied_rounded),
                (1, tr('health_mood_okay'), Icons.sentiment_satisfied_rounded),
                (2, tr('health_mood_tired'), Icons.sentiment_neutral_rounded),
                (3, tr('health_mood_very_tired'), Icons.sentiment_very_dissatisfied_rounded),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _bigChoice(c, label, icon, _mood == i, () => setState(() => _mood = _mood == i ? null : i), compact: true),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _sliderRow(c, _sleep.toStringAsFixed(1), tr('health_hours_sleep'), _sleep, 3, 12, (v) => setState(() => _sleep = v)),
          _sliderRow(c, _weeks.round().toString(), tr('health_weeks_like_this'), _weeks, 0, 52, (v) => setState(() => _weeks = v)),
          const SizedBox(height: 6),
          Text(tr('health_warning_signs'), style: TextStyle(color: c.ink, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          for (final s in urgentWarningSigns)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              dense: true,
              title: Text(s, style: const TextStyle(fontSize: 13)),
              value: _signs.contains(s),
              onChanged: (on) => setState(() => on == true ? _signs.add(s) : _signs.remove(s)),
            ),
        ],
      );

  Widget _historyCard(MonovaColors c) => _optional(
        c,
        trf('health_saved_checks', {'n': _history.length}),
        Icons.history_rounded,
        [
          Text(progressMessage(_history), style: TextStyle(color: c.ink, height: 1.4)),
          const SizedBox(height: 10),
          WeightChart(entries: _history),
          const SizedBox(height: 8),
          for (final e in _history)
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${e.savedAt.day}/${e.savedAt.month}/${e.savedAt.year}  ·  BMI ${e.bmi.toStringAsFixed(1)}  ·  ${e.weightKg.toStringAsFixed(1)} kg',
                    style: TextStyle(color: c.ink),
                  ),
                ),
                IconButton(
                  tooltip: tr('health_edit'),
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HealthScreen(editing: e))),
                ),
                IconButton(tooltip: tr('common_delete'), icon: const Icon(Icons.delete_outline), onPressed: () => _delete(e)),
              ],
            ),
        ],
        openByDefault: false,
      );

  // ---- small building blocks ----

  Widget _card(MonovaColors c, String title, IconData icon, List<Widget> children) => MonovaCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: c.accentStart, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: TextStyle(color: c.ink, fontSize: 16, fontWeight: FontWeight.w800))),
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      );

  Widget _optional(MonovaColors c, String title, IconData icon, List<Widget> children, {bool openByDefault = false}) => MonovaCard(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Material(color: Colors.transparent, child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: openByDefault,
            tilePadding: const EdgeInsets.symmetric(horizontal: 10),
            childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            leading: Icon(icon, color: c.accentStart),
            title: Text(title, style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
            subtitle: Text(tr('health_optional'), style: TextStyle(color: c.muted, fontSize: 12)),
            children: children,
          ),
        )),
      );

  Widget _bigChoice(MonovaColors c, String label, IconData icon, bool selected, VoidCallback onTap, {bool compact = false}) {
    const highlight = Color(0xFF2EB872);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: EdgeInsets.symmetric(vertical: compact ? 10 : 14, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? highlight.withValues(alpha: 0.16) : c.glassFill,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? highlight : c.border, width: selected ? 2 : 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: selected ? highlight : c.muted, size: compact ? 24 : 28),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.ink, fontSize: compact ? 12 : 14, fontWeight: selected ? FontWeight.w800 : FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sliderRow(MonovaColors c, String value, String unit, double current, double min, double max, void Function(double) onChanged) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value, style: TextStyle(color: c.ink, fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(width: 6),
              Flexible(child: Text(unit, style: TextStyle(color: c.muted, fontSize: 14))),
            ],
          ),
          Slider(value: current.clamp(min, max).toDouble(), min: min, max: max, onChanged: onChanged),
        ],
      );

  Widget _dropdown<T>(MonovaColors c, String label, T value, List<T> options, void Function(T) onChanged, {String? suffix}) =>
      DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, suffixText: suffix),
        items: [for (final o in options) DropdownMenuItem<T>(value: o, child: Text('$o', style: TextStyle(color: c.ink)))],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      );

  String _activityShort(ActivityLevel a) => switch (a) {
        ActivityLevel.low => tr('health_act_low'),
        ActivityLevel.light => tr('health_act_light'),
        ActivityLevel.moderate => tr('health_act_moderate'),
        ActivityLevel.high => tr('health_act_high'),
      };

  IconData _activityIcon(ActivityLevel a) => switch (a) {
        ActivityLevel.low => Icons.chair_alt_rounded,
        ActivityLevel.light => Icons.directions_walk_rounded,
        ActivityLevel.moderate => Icons.directions_bike_rounded,
        ActivityLevel.high => Icons.fitness_center_rounded,
      };
}
