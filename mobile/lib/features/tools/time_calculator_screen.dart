import 'package:flutter/material.dart';

import '../../core/calc_ui.dart';
import '../../core/theme.dart';
import '../../core/time_calc.dart';

enum _TimeMode { duration, shift, zones }

/// Time calculator: how long between two clock times, a time plus or minus a duration, and a time converted between
/// zones. Works from the times typed or picked on this phone, with no network.
class TimeCalculatorScreen extends StatefulWidget {
  const TimeCalculatorScreen({super.key});

  @override
  State<TimeCalculatorScreen> createState() => _TimeCalculatorScreenState();
}

class _TimeCalculatorScreenState extends State<TimeCalculatorScreen> {
  _TimeMode _mode = _TimeMode.duration;

  // Between two times.
  TimeOfDay _start = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 17, minute: 30);

  // Plus or minus a duration.
  TimeOfDay _base = const TimeOfDay(hour: 9, minute: 0);
  bool _subtract = false;
  final _hours = TextEditingController(text: '2');
  final _minutes = TextEditingController(text: '30');

  // Between time zones.
  TimeZoneOption _from = timeZones.first;
  TimeZoneOption _to = timeZones[1];
  TimeOfDay _zoneTime = const TimeOfDay(hour: 10, minute: 0);

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  static int _mins(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _pick(TimeOfDay current, ValueChanged<TimeOfDay> onPicked) async {
    final picked = await showTimePicker(context: context, initialTime: current);
    if (picked != null) setState(() => onPicked(picked));
  }

  @override
  Widget build(BuildContext context) {
    return CalcPage(
      title: 'Time calculator',
      children: [
        SegmentedButton<_TimeMode>(
          segments: const [
            ButtonSegment(value: _TimeMode.duration, label: Text('Between'), icon: Icon(Icons.swap_horiz_rounded)),
            ButtonSegment(value: _TimeMode.shift, label: Text('Add / minus'), icon: Icon(Icons.add_rounded)),
            ButtonSegment(value: _TimeMode.zones, label: Text('Time zones'), icon: Icon(Icons.public_rounded)),
          ],
          selected: {_mode},
          onSelectionChanged: (s) => setState(() => _mode = s.first),
        ),
        const SizedBox(height: 14),
        switch (_mode) {
          _TimeMode.duration => _duration(),
          _TimeMode.shift => _shift(),
          _TimeMode.zones => _zones(),
        },
      ],
    );
  }

  Widget _duration() {
    final minutes = minutesBetween(_mins(_start), _mins(_end));
    final crosses = _mins(_end) < _mins(_start);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CalcHeroTile(label: 'Time between', value: formatMinutes(minutes)),
        const SizedBox(height: 12),
        CalcCard(
          title: 'Times',
          child: Column(
            children: [
              _TimeRow(label: 'Start', value: _start, onTap: () => _pick(_start, (t) => _start = t)),
              _TimeRow(label: 'End', value: _end, onTap: () => _pick(_end, (t) => _end = t)),
            ],
          ),
        ),
        CalcStatGrid(items: [
          ('In minutes', '$minutes'),
          ('In hours', (minutes / 60).toStringAsFixed(2)),
        ]),
        if (crosses)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('The end is on the next day.', style: TextStyle(color: context.monova.muted)),
          ),
      ],
    );
  }

  Widget _shift() {
    final c = context.monova;
    final h = int.tryParse(_hours.text.trim()) ?? 0;
    final m = int.tryParse(_minutes.text.trim()) ?? 0;
    final amount = (h < 0 || m < 0) ? 0 : h * 60 + m;
    final result = shiftTime(_mins(_base), _subtract ? -amount : amount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CalcHeroTile(
          label: _subtract ? 'Time minus duration' : 'Time plus duration',
          value: clockText(result.minutes),
        ),
        if (result.days != 0)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(dayShiftText(result.days), style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
          ),
        const SizedBox(height: 4),
        CalcCard(
          title: 'Start',
          child: _TimeRow(label: 'Time', value: _base, onTap: () => _pick(_base, (t) => _base = t)),
        ),
        CalcCard(
          title: 'Duration',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Add'), icon: Icon(Icons.add_rounded)),
                  ButtonSegment(value: true, label: Text('Subtract'), icon: Icon(Icons.remove_rounded)),
                ],
                selected: {_subtract},
                onSelectionChanged: (s) => setState(() => _subtract = s.first),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _NumberField(controller: _hours, label: 'Hours', onChanged: () => setState(() {}))),
                  const SizedBox(width: 12),
                  Expanded(child: _NumberField(controller: _minutes, label: 'Minutes', onChanged: () => setState(() {}))),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _zones() {
    final c = context.monova;
    final converted = convertZone(_mins(_zoneTime), _from, _to);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CalcHeroTile(label: 'Time in ${_to.name}', value: clockText(converted.minutes)),
        if (converted.days != 0)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(dayShiftText(converted.days), style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
          ),
        const SizedBox(height: 4),
        CalcCard(
          title: 'Convert',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ZoneDropdown(label: 'From', value: _from, onChanged: (z) => setState(() => _from = z)),
              const SizedBox(height: 12),
              _ZoneDropdown(label: 'To', value: _to, onChanged: (z) => setState(() => _to = z)),
              const SizedBox(height: 4),
              _TimeRow(label: 'Time in ${_from.name}', value: _zoneTime, onTap: () => _pick(_zoneTime, (t) => _zoneTime = t)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'Uses fixed offsets from UTC, so daylight saving is not applied. ${_from.offsetLabel} to ${_to.offsetLabel}.',
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({required this.label, required this.value, required this.onTap});

  final String label;
  final TimeOfDay value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(child: Text(label, style: TextStyle(color: c.muted, fontWeight: FontWeight.w600))),
            Text(
              value.format(context),
              style: TextStyle(color: c.ink, fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 6),
            Icon(Icons.schedule_rounded, size: 18, color: c.accentStart),
          ],
        ),
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({required this.controller, required this.label, required this.onChanged});

  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label, isDense: true),
      onChanged: (_) => onChanged(),
    );
  }
}

class _ZoneDropdown extends StatelessWidget {
  const _ZoneDropdown({required this.label, required this.value, required this.onChanged});

  final String label;
  final TimeZoneOption value;
  final ValueChanged<TimeZoneOption> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<TimeZoneOption>(
      key: ValueKey('$label-${value.name}'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, isDense: true),
      items: [
        for (final z in timeZones) DropdownMenuItem(value: z, child: Text('${z.name}  ${z.offsetLabel}', overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (z) {
        if (z != null) onChanged(z);
      },
    );
  }
}
