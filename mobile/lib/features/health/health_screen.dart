import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/fatigue_assessment.dart';
import '../../core/health_history.dart';
import '../../core/health_measures.dart';
import '../../core/health_summary.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'health_result_screen.dart';
import 'weight_chart.dart';

/// Body areas the user can mark as where they notice extra fat. Self-reported only; never measured.
const bodyAreas = <String>['Abdomen / belly', 'Waist', 'Hips', 'Thighs', 'Arms', 'Overall body'];

const _stepTitles = ['About you', 'Height and weight', 'Activity and measures', 'Energy check'];

/// Personal health check, in short steps. One question group on screen at a time. Stays on this phone.
class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key, this.editing});

  /// A saved check to edit. Saving then replaces that entry.
  final HealthEntry? editing;

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _heightIn = TextEditingController();
  final _weight = TextEditingController();
  final _waist = TextEditingController();
  final _hip = TextEditingController();
  final _sleep = TextEditingController(text: '7');
  final _weeks = TextEditingController(text: '0');

  int _step = 0;
  bool? _male;
  bool _feetInches = false;
  bool _pounds = false;
  ActivityLevel _activity = ActivityLevel.light;
  int _energy = 0;
  int _wake = 0;
  int _exerciseDays = 3;
  int _dailyActivity = 1;
  bool _skipEnergy = false;
  final _warningSigns = <String>{};
  final _areas = <String>{};

  String? _error;
  List<HealthEntry> _history = const [];

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      _male = e.male;
      _age.text = '${e.age}';
      _height.text = e.heightCm.toStringAsFixed(0);
      _weight.text = e.weightKg.toStringAsFixed(1);
      if (e.waistCm != null) _waist.text = e.waistCm!.toStringAsFixed(0);
      if (e.hipCm != null) _hip.text = e.hipCm!.toStringAsFixed(0);
      _activity = ActivityLevel.values.firstWhere((a) => a.name == e.activity, orElse: () => ActivityLevel.light);
    }
    _loadHistory();
  }

  @override
  void dispose() {
    for (final c in [_age, _height, _heightIn, _weight, _waist, _hip, _sleep, _weeks]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final list = await HealthHistory().load();
    if (mounted) setState(() => _history = list);
  }

  double? _num(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));

  /// The message for the first wrong input on this step, or null when the step can be left.
  String? _stepError(int step) {
    if (step == 0) {
      final age = int.tryParse(_age.text.trim());
      if (age == null) return 'Enter your age in years.';
      return checkAge(age);
    }
    if (step == 1) {
      double heightCm;
      if (_feetInches) {
        final ft = int.tryParse(_height.text.trim());
        final inch = double.tryParse(_heightIn.text.trim()) ?? 0;
        if (ft == null || inch < 0 || inch >= 12) return 'Enter feet (0 to 8) and inches (0 to 11.9).';
        heightCm = feetInchesToCm(feet: ft, inches: inch);
      } else {
        final cm = _num(_height);
        if (cm == null) return 'Enter your height in centimetres.';
        heightCm = cm;
      }
      final heightError = checkHeightCm(heightCm);
      if (heightError != null) return heightError;
      final w = _num(_weight);
      if (w == null) return 'Enter your weight.';
      return checkWeightKg(_pounds ? poundsToKg(w) : w);
    }
    return null;
  }

  /// Works out the metric values from whatever units the user picked, and returns a message if an input is wrong.
  ({HealthInput? input, String? error}) _readInput() {
    for (var s = 0; s < 2; s++) {
      final e = _stepError(s);
      if (e != null) return (input: null, error: e);
    }
    final age = int.parse(_age.text.trim());
    final heightCm = _feetInches
        ? feetInchesToCm(feet: int.parse(_height.text.trim()), inches: double.tryParse(_heightIn.text.trim()) ?? 0)
        : _num(_height)!;
    final w = _num(_weight)!;
    final weightKg = _pounds ? poundsToKg(w) : w;

    double? waistCm;
    if (_waist.text.trim().isNotEmpty) {
      waistCm = _num(_waist);
      if (waistCm == null) return (input: null, error: 'Waist must be a number, in centimetres.');
      final e = checkWaistCm(waistCm);
      if (e != null) return (input: null, error: e);
    }
    double? hipCm;
    if (_hip.text.trim().isNotEmpty) {
      hipCm = _num(_hip);
      if (hipCm == null) return (input: null, error: 'Hip must be a number, in centimetres.');
      final e = checkHipCm(hipCm);
      if (e != null) return (input: null, error: e);
    }

    FatigueResult? fatigue;
    if (!_skipEnergy) {
      final sleep = _num(_sleep);
      if (sleep == null || sleep < 0 || sleep > 24) return (input: null, error: 'Sleep hours should be between 0 and 24.');
      final weeks = int.tryParse(_weeks.text.trim());
      if (weeks == null || weeks < 0 || weeks > 520) return (input: null, error: 'Weeks with tiredness should be between 0 and 520.');
      fatigue = assessFatigue(FatigueAnswers(
        energyThroughDay: _energy,
        tiredOnWaking: _wake,
        tiredInNormalActivity: 0,
        sleepHours: sleep,
        exerciseDaysPerWeek: _exerciseDays,
        dailyActivity: _dailyActivity,
        weeksWithFatigue: weeks,
      ));
    }

    return (
      input: HealthInput(
        age: age,
        male: _male,
        heightCm: heightCm,
        weightKg: weightKg,
        activity: _activity,
        waistCm: waistCm,
        hipCm: hipCm,
        fatigue: fatigue,
      ),
      error: null,
    );
  }

  void _next() {
    final e = _stepError(_step);
    if (e != null) {
      setState(() => _error = e);
      return;
    }
    setState(() {
      _error = null;
      _step++;
    });
  }

  void _back() => setState(() {
        _error = null;
        if (_step > 0) _step--;
      });

  Future<void> _showResult() async {
    final read = _readInput();
    if (read.input == null) {
      setState(() => _error = read.error);
      return;
    }
    final input = read.input!;
    setState(() => _error = null);
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => HealthResultScreen(
        input: input,
        summary: buildHealthSummary(input),
        fatigue: input.fatigue,
        warningSigns: _warningSigns,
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
        title: const Text('Delete this check?'),
        content: const Text('It will be removed from this phone. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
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
    final last = _step == _stepTitles.length - 1;
    final optional = _step >= 2;
    return Scaffold(
      appBar: AppBar(title: Text(widget.editing == null ? 'Health check' : 'Edit health check')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              if (_step > 0)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(96, 50)),
                  onPressed: _back,
                  child: const Text('Back'),
                )
              else
                const SizedBox(width: 96),
              const SizedBox(width: 10),
              Expanded(
                child: last && !_skipEnergy
                    ? FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                        onPressed: _showResult,
                        icon: const Icon(Icons.insights_rounded),
                        label: const Text('See my summary'),
                      )
                    : FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                        onPressed: last ? _showResult : _next,
                        child: Text(last ? 'See my summary' : 'Next'),
                      ),
              ),
              if (optional && !last) ...[
                const SizedBox(width: 10),
                TextButton(onPressed: _next, child: const Text('Skip')),
              ],
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          _progress(c),
          const SizedBox(height: 14),
          if (_error != null) ...[
            MonovaCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, color: c.expense),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_error!, style: TextStyle(color: c.expense, height: 1.4))),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          ..._stepChildren(c),
          if (_step == 0 && _history.isNotEmpty) ..._historyChildren(c),
        ],
      ),
    );
  }

  Widget _progress(MonovaColors c) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Step ${_step + 1} of ${_stepTitles.length}', style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < _stepTitles.length; i++)
                Expanded(
                  child: Container(
                    height: 6,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: i <= _step ? c.accentStart : c.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(_stepTitles[_step], style: TextStyle(color: c.ink, fontSize: 22, fontWeight: FontWeight.w800)),
        ],
      );

  List<Widget> _stepChildren(MonovaColors c) => switch (_step) {
        0 => _aboutStep(c),
        1 => _bodyStep(c),
        2 => _measuresStep(c),
        _ => _energyStep(c),
      };

  List<Widget> _aboutStep(MonovaColors c) => [
        _introCard(c),
        const SizedBox(height: 14),
        _card(c, [
          Text('Sex', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Male'), icon: Icon(Icons.male_rounded)),
              ButtonSegment(value: 1, label: Text('Female'), icon: Icon(Icons.female_rounded)),
              ButtonSegment(value: 2, label: Text('Skip')),
            ],
            selected: {_male == true ? 0 : (_male == false ? 1 : 2)},
            onSelectionChanged: (s) => setState(() => _male = s.first == 0 ? true : (s.first == 1 ? false : null)),
          ),
          const SizedBox(height: 6),
          Text('Used only for the waist limits.', style: _hint(c)),
          const SizedBox(height: 16),
          TextField(
            controller: _age,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 20),
            decoration: const InputDecoration(labelText: 'Age (years)', suffixText: 'years', prefixIcon: Icon(Icons.cake_outlined)),
          ),
        ]),
      ];

  List<Widget> _bodyStep(MonovaColors c) => [
        _card(c, [
          Text('Height', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('cm')),
              ButtonSegment(value: true, label: Text('ft / in')),
            ],
            selected: {_feetInches},
            onSelectionChanged: (s) => setState(() => _feetInches = s.first),
          ),
          const SizedBox(height: 12),
          if (_feetInches)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _height,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(fontSize: 20),
                    decoration: const InputDecoration(labelText: 'Feet', suffixText: 'ft'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _heightIn,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(fontSize: 20),
                    decoration: const InputDecoration(labelText: 'Inches', suffixText: 'in'),
                  ),
                ),
              ],
            )
          else
            TextField(
              controller: _height,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 20),
              decoration: const InputDecoration(labelText: 'Height (cm)', suffixText: 'cm', prefixIcon: Icon(Icons.height_rounded)),
            ),
        ]),
        const SizedBox(height: 12),
        _card(c, [
          Text('Weight', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('kg')),
              ButtonSegment(value: true, label: Text('lb')),
            ],
            selected: {_pounds},
            onSelectionChanged: (s) => setState(() => _pounds = s.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _weight,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(fontSize: 20),
            decoration: InputDecoration(
              labelText: 'Weight (${_pounds ? 'lb' : 'kg'})',
              suffixText: _pounds ? 'lb' : 'kg',
              prefixIcon: const Icon(Icons.monitor_weight_outlined),
            ),
          ),
        ]),
      ];

  List<Widget> _measuresStep(MonovaColors c) => [
        _card(c, [
          Text('How active are you?', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          DropdownButtonFormField<ActivityLevel>(
            initialValue: _activity,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Activity level'),
            items: [for (final a in ActivityLevel.values) DropdownMenuItem(value: a, child: Text(activityLabel(a)))],
            onChanged: (v) => setState(() => _activity = v ?? _activity),
          ),
        ]),
        const SizedBox(height: 12),
        _card(c, [
          Text('Body measures (optional)', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('A soft tape: waist at the navel, hips at the widest point.', style: _hint(c)),
          const SizedBox(height: 12),
          TextField(
            controller: _waist,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Waist (cm)', suffixText: 'cm', prefixIcon: Icon(Icons.straighten_outlined)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _hip,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Hip (cm)', suffixText: 'cm', prefixIcon: Icon(Icons.straighten_outlined)),
          ),
        ]),
        const SizedBox(height: 12),
        _card(c, [
          Text('Where do you notice extra fat? (optional)', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Your own notes, not a measurement.', style: _hint(c)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in bodyAreas)
                FilterChip(
                  label: Text(a),
                  selected: _areas.contains(a),
                  onSelected: (on) => setState(() => on ? _areas.add(a) : _areas.remove(a)),
                ),
            ],
          ),
        ]),
      ];

  List<Widget> _energyStep(MonovaColors c) => [
        _card(c, [
          Text('A few quick questions about how you feel. This is optional.', style: _hint(c)),
          const SizedBox(height: 12),
          _choice('How is your energy through the day?', _energy, const ['Good all day', 'Dips in the afternoon', 'Low most of the day', 'Very low all day'], (v) => _energy = v),
          _choice('Do you feel tired when you wake up?', _wake, const ['Wake up refreshed', 'A little tired', 'Tired for much of the morning', 'Hard to get up at all'], (v) => _wake = v),
          TextField(
            controller: _sleep,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Hours of sleep on a typical night', suffixText: 'hours'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            initialValue: _exerciseDays,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Days of exercise in a week (walking counts)'),
            items: [for (var d = 0; d <= 7; d++) DropdownMenuItem(value: d, child: Text('$d'))],
            onChanged: (v) => setState(() => _exerciseDays = v ?? _exerciseDays),
          ),
          const SizedBox(height: 10),
          _choice('Your daily activity', _dailyActivity, const ['Active job or regular movement', 'Mostly standing or light work', 'Mostly sitting'], (v) => _dailyActivity = v),
          TextField(
            controller: _weeks,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Weeks you have felt like this', suffixText: 'weeks'),
          ),
        ]),
        const SizedBox(height: 12),
        _card(c, [
          Text('Do any of these apply to you right now?', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
          for (final s in urgentWarningSigns)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(s, style: const TextStyle(fontSize: 14)),
              value: _warningSigns.contains(s),
              onChanged: (on) => setState(() => on == true ? _warningSigns.add(s) : _warningSigns.remove(s)),
            ),
        ]),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => setState(() {
            _skipEnergy = true;
            _showResult();
          }),
          icon: const Icon(Icons.skip_next_rounded),
          label: const Text('Skip this and see my summary'),
        ),
      ];

  List<Widget> _historyChildren(MonovaColors c) => [
        const SizedBox(height: 22),
        Text('Your saved checks', style: TextStyle(color: c.ink, fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        MonovaCard(padding: const EdgeInsets.all(14), child: Text(progressMessage(_history), style: TextStyle(color: c.ink, height: 1.4))),
        const SizedBox(height: 8),
        MonovaCard(padding: const EdgeInsets.all(14), child: WeightChart(entries: _history)),
        const SizedBox(height: 8),
        for (final e in _history)
          MonovaCard(
            padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${e.savedAt.day}/${e.savedAt.month}/${e.savedAt.year} · BMI ${e.bmi.toStringAsFixed(1)} · ${e.weightKg.toStringAsFixed(1)} kg',
                    style: TextStyle(color: c.ink),
                  ),
                ),
                IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HealthScreen(editing: e))),
                ),
                IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: () => _delete(e)),
              ],
            ),
          ),
      ];

  Widget _introCard(MonovaColors c) => MonovaCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.lock_outline_rounded, color: c.accentStart),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Your answers stay on this phone. This is general information, not a medical diagnosis.',
                style: TextStyle(color: c.ink, height: 1.4),
              ),
            ),
          ],
        ),
      );

  Widget _card(MonovaColors c, List<Widget> children) => MonovaCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  TextStyle _hint(MonovaColors c) => TextStyle(color: c.muted, fontSize: 12, height: 1.4);

  Widget _choice(String question, int value, List<String> options, void Function(int) set) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: DropdownButtonFormField<int>(
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: question),
          items: [for (var i = 0; i < options.length; i++) DropdownMenuItem(value: i, child: Text(options[i]))],
          onChanged: (v) => setState(() => set(v ?? value)),
        ),
      );
}
