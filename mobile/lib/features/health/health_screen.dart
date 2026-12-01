import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/fatigue_assessment.dart';
import '../../core/health_history.dart';
import '../../core/health_measures.dart';
import '../../core/health_summary.dart';
import 'health_result_screen.dart';
import 'weight_chart.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Body areas the user can mark as where they notice extra fat. Self-reported only; never measured.
const bodyAreas = <String>['Abdomen / belly', 'Waist', 'Hips', 'Thighs', 'Arms', 'Overall body'];

/// Personal health assessment: BMI, body measures, energy check, a summary, and saved history. Stays on this phone.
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

  bool? _male;
  bool _feetInches = false;
  bool _pounds = false;
  ActivityLevel _activity = ActivityLevel.light;
  int _energy = 0;
  int _wake = 0;
  int _tiredActivity = 0;
  int _exerciseDays = 3;
  int _dailyActivity = 1;
  final _warningSigns = <String>{};
  final _areas = <String>{};

  String? _error;
  List<HealthEntry> _history = const [];
  bool _showEnergy = false;
  final _scroll = ScrollController();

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
    _scroll.dispose();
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

  /// Works out the metric values from whatever units the user picked, and returns a message if an input is wrong.
  ({HealthInput? input, String? error}) _readInput() {
    final age = int.tryParse(_age.text.trim());
    if (age == null) return (input: null, error: 'Enter your age in years.');
    final ageError = checkAge(age);
    if (ageError != null) return (input: null, error: ageError);

    double heightCm;
    if (_feetInches) {
      final ft = int.tryParse(_height.text.trim());
      final inch = double.tryParse(_heightIn.text.trim()) ?? 0;
      if (ft == null || inch < 0 || inch >= 12) return (input: null, error: 'Enter feet (0 to 8) and inches (0 to 11.9).');
      heightCm = feetInchesToCm(feet: ft, inches: inch);
    } else {
      final cm = _num(_height);
      if (cm == null) return (input: null, error: 'Enter your height in centimetres.');
      heightCm = cm;
    }
    final heightError = checkHeightCm(heightCm);
    if (heightError != null) return (input: null, error: heightError);

    final w = _num(_weight);
    if (w == null) return (input: null, error: 'Enter your weight.');
    final weightKg = _pounds ? poundsToKg(w) : w;
    final weightError = checkWeightKg(weightKg);
    if (weightError != null) return (input: null, error: weightError);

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

    final sleep = _num(_sleep);
    if (sleep == null || sleep < 0 || sleep > 24) return (input: null, error: 'Sleep hours should be between 0 and 24.');
    final weeks = int.tryParse(_weeks.text.trim());
    if (weeks == null || weeks < 0 || weeks > 520) return (input: null, error: 'Weeks with tiredness should be between 0 and 520.');

    final fatigue = assessFatigue(FatigueAnswers(
      energyThroughDay: _energy,
      tiredOnWaking: _wake,
      tiredInNormalActivity: _tiredActivity,
      sleepHours: sleep,
      exerciseDaysPerWeek: _exerciseDays,
      dailyActivity: _dailyActivity,
      weeksWithFatigue: weeks,
    ));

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
    return Scaffold(
      appBar: AppBar(title: const Text('Health check')),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          ..._formChildren(c),
          const SizedBox(height: 22),
          const SectionTitle('History on this phone'),
          const SizedBox(height: 8),
          if (_history.isEmpty)
            Text('No saved checks yet. Save one to start your history.', style: TextStyle(color: c.muted))
          else ...[
            MonovaCard(
              padding: const EdgeInsets.all(14),
              child: Text(progressMessage(_history), style: TextStyle(color: c.ink, height: 1.4)),
            ),
            const SizedBox(height: 8),
            MonovaCard(padding: const EdgeInsets.all(14), child: WeightChart(entries: _history)),
            const SizedBox(height: 8),
            for (final e in _history)
              MonovaCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${e.savedAt.day}/${e.savedAt.month}/${e.savedAt.year} · BMI ${e.bmi.toStringAsFixed(1)} · ${e.weightKg.toStringAsFixed(1)} kg'
                        '${e.waistCm != null ? ' · waist ${e.waistCm!.toStringAsFixed(0)} cm' : ''}',
                        style: TextStyle(color: c.ink),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HealthScreen(editing: e))),
                    ),
                    IconButton(
                      tooltip: 'Delete',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(e),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  List<Widget> _formChildren(MonovaColors c) => [
        Text(
          'Your answers stay on this phone. This is general information, not a medical diagnosis.',
          style: TextStyle(color: c.muted, height: 1.4),
        ),
        const SizedBox(height: 14),
        const SectionTitle('About you'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(label: const Text('Male'), selected: _male == true, onSelected: (_) => setState(() => _male = true)),
            ChoiceChip(label: const Text('Female'), selected: _male == false, onSelected: (_) => setState(() => _male = false)),
            ChoiceChip(label: const Text('Prefer not to say'), selected: _male == null, onSelected: (_) => setState(() => _male = null)),
          ],
        ),
        const SizedBox(height: 10),
        TextField(controller: _age, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], decoration: const InputDecoration(labelText: 'Age (years)')),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(label: const Text('cm'), selected: !_feetInches, onSelected: (_) => setState(() => _feetInches = false)),
            ChoiceChip(label: const Text('ft / in'), selected: _feetInches, onSelected: (_) => setState(() => _feetInches = true)),
          ],
        ),
        const SizedBox(height: 8),
        if (_feetInches)
          Row(
            children: [
              Expanded(child: TextField(controller: _height, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Feet'))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: _heightIn, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Inches'))),
            ],
          )
        else
          TextField(controller: _height, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Height (cm)')),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(label: const Text('kg'), selected: !_pounds, onSelected: (_) => setState(() => _pounds = false)),
            ChoiceChip(label: const Text('lb'), selected: _pounds, onSelected: (_) => setState(() => _pounds = true)),
          ],
        ),
        const SizedBox(height: 8),
        TextField(controller: _weight, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Weight (${_pounds ? 'lb' : 'kg'})')),
        const SizedBox(height: 10),
        DropdownButtonFormField<ActivityLevel>(
          initialValue: _activity,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Activity level'),
          items: [for (final a in ActivityLevel.values) DropdownMenuItem(value: a, child: Text(activityLabel(a)))],
          onChanged: (v) => setState(() => _activity = v ?? _activity),
        ),
        const SizedBox(height: 14),
        const SectionTitle('Body measurements (optional)'),
        const SizedBox(height: 8),
        Text('Measure with a soft tape, around the navel for the waist and at the widest part for the hips. Leave blank if you prefer.', style: TextStyle(color: c.muted, fontSize: 12, height: 1.4)),
        const SizedBox(height: 8),
        TextField(controller: _waist, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Waist (cm)')),
        const SizedBox(height: 10),
        TextField(controller: _hip, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Hip (cm)')),
        const SizedBox(height: 14),
        const SectionTitle('Where you notice extra fat (your own notes)'),
        const SizedBox(height: 6),
        Text('Self-reported, not a measurement. BMI cannot show where fat is stored.', style: TextStyle(color: c.muted, fontSize: 12)),
        const SizedBox(height: 8),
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
        const SizedBox(height: 14),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Energy and tiredness check'),
          subtitle: const Text('A few quick questions about how you feel day to day.'),
          value: _showEnergy,
          onChanged: (v) => setState(() => _showEnergy = v),
        ),
        if (_showEnergy) ..._energyChildren(c),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: TextStyle(color: c.expense, height: 1.4)),
        ],
        const SizedBox(height: 16),
        FilledButton(onPressed: _showResult, child: const Text('See my summary')),
      ];

  List<Widget> _energyChildren(MonovaColors c) => [
        const SizedBox(height: 8),
        _choice('How is your energy through the day?', _energy, const ['Good all day', 'Dips in the afternoon', 'Low most of the day', 'Very low all day'], (v) => _energy = v),
        _choice('Do you feel tired when you wake up?', _wake, const ['Wake up refreshed', 'A little tired', 'Tired for much of the morning', 'Hard to get up at all'], (v) => _wake = v),
        _choice('Do you get tired during normal activities?', _tiredActivity, const ['No', 'After longer tasks', 'After short tasks', 'Even when resting'], (v) => _tiredActivity = v),
        TextField(controller: _sleep, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Hours of sleep on a typical night')),
        const SizedBox(height: 10),
        DropdownButtonFormField<int>(
          initialValue: _exerciseDays,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Days of exercise (brisk walking counts) in a week'),
          items: [for (var d = 0; d <= 7; d++) DropdownMenuItem(value: d, child: Text('$d')) ],
          onChanged: (v) => setState(() => _exerciseDays = v ?? _exerciseDays),
        ),
        const SizedBox(height: 10),
        _choice('Your daily activity', _dailyActivity, const ['Active job or regular movement', 'Mostly standing or light work', 'Mostly sitting'], (v) => _dailyActivity = v),
        TextField(controller: _weeks, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], decoration: const InputDecoration(labelText: 'How many weeks have you felt like this?')),
        const SizedBox(height: 12),
        Text('Do any of these apply to you right now?', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
        for (final s in urgentWarningSigns)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(s),
            value: _warningSigns.contains(s),
            onChanged: (on) => setState(() => on == true ? _warningSigns.add(s) : _warningSigns.remove(s)),
          ),
      ];

  Widget _choice(String question, int value, List<String> options, void Function(int) set) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: DropdownButtonFormField<int>(
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: question),
          items: [for (var i = 0; i < options.length; i++) DropdownMenuItem(value: i, child: Text(options[i]))],
          onChanged: (v) => setState(() => set(v ?? value)),
        ),
      );

}
