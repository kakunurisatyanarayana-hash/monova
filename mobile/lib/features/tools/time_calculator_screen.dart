import 'package:flutter/material.dart';

import '../../core/calc_ui.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/time_calc.dart';

enum _TimeMode { between, shift, zones }

/// Time calculator: the time between two clocks, a time plus or minus hours and minutes, and a time converted between
/// any two zones of the world (daylight saving applied). Works offline; the zone list is bundled with the app.
class TimeCalculatorScreen extends StatefulWidget {
  const TimeCalculatorScreen({super.key});

  @override
  State<TimeCalculatorScreen> createState() => _TimeCalculatorScreenState();
}

class _TimeCalculatorScreenState extends State<TimeCalculatorScreen> {
  _TimeMode _mode = _TimeMode.between;

  TimeOfDay _start = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 17, minute: 30);

  TimeOfDay _base = const TimeOfDay(hour: 9, minute: 0);
  bool _subtract = false;
  final _hours = TextEditingController(text: '2');
  final _minutes = TextEditingController(text: '30');

  String _fromZone = 'Asia/Kolkata';
  String _toZone = 'Etc/UTC';
  TimeOfDay _zoneTime = const TimeOfDay(hour: 10, minute: 0);

  @override
  void initState() {
    super.initState();
    initTimeZones();
  }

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

  Future<void> _pickZone(bool from) async {
    final chosen = await showZonePicker(context, from ? _fromZone : _toZone);
    if (chosen != null) {
      setState(() => from ? _fromZone = chosen : _toZone = chosen);
    }
  }

  void _addQuick(int minutes) {
    final total = (int.tryParse(_hours.text) ?? 0) * 60 + (int.tryParse(_minutes.text) ?? 0) + minutes;
    setState(() {
      _hours.text = '${total ~/ 60}';
      _minutes.text = '${total % 60}';
    });
  }

  @override
  Widget build(BuildContext context) {
    return CalcPage(
      title: tr('fin_time_title'),
      children: [
        Center(
          child: SegmentedButton<_TimeMode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: _TimeMode.between, label: Text(tr('fin_time_between'))),
              ButtonSegment(value: _TimeMode.shift, label: Text(tr('fin_time_add_minus'))),
              ButtonSegment(value: _TimeMode.zones, label: Text(tr('fin_time_zones'))),
            ],
            selected: {_mode},
            onSelectionChanged: (s) => setState(() => _mode = s.first),
          ),
        ),
        const SizedBox(height: 16),
        switch (_mode) {
          _TimeMode.between => _between(),
          _TimeMode.shift => _shift(),
          _TimeMode.zones => _zones(),
        },
      ],
    );
  }

  Widget _between() {
    final c = context.monova;
    final minutes = minutesBetween(_mins(_start), _mins(_end));
    final crosses = _mins(_end) < _mins(_start);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ResultCard(label: tr('fin_time_result_between'), value: formatMinutes(minutes), note: crosses ? tr('fin_time_next_day') : null),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _TimeCard(label: tr('fin_time_start'), time: _start, onTap: () => _pick(_start, (t) => _start = t))),
            const SizedBox(width: 12),
            Expanded(child: _TimeCard(label: tr('fin_time_end'), time: _end, onTap: () => _pick(_end, (t) => _end = t))),
          ],
        ),
        const SizedBox(height: 12),
        CalcStatGrid(items: [
          (tr('fin_time_in_minutes'), '$minutes'),
          (tr('fin_time_in_hours'), (minutes / 60).toStringAsFixed(2)),
        ]),
        const SizedBox(height: 8),
        Text(tr('fin_time_tap'), style: TextStyle(color: c.muted, fontSize: 12)),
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
        _ResultCard(
          label: trf(_subtract ? 'fin_time_minus' : 'fin_time_plus', {'amount': formatMinutes(amount)}),
          value: clockText(result.minutes),
          note: result.days == 0 ? null : dayShiftText(result.days),
        ),
        const SizedBox(height: 12),
        _TimeCard(label: tr('fin_time_starting'), time: _base, onTap: () => _pick(_base, (t) => _base = t)),
        const SizedBox(height: 12),
        CalcCard(
          title: tr('fin_time_duration'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: false, label: Text(tr('fin_time_add')), icon: const Icon(Icons.add_rounded)),
                  ButtonSegment(value: true, label: Text(tr('fin_time_subtract')), icon: const Icon(Icons.remove_rounded)),
                ],
                selected: {_subtract},
                onSelectionChanged: (s) => setState(() => _subtract = s.first),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _NumberField(controller: _hours, label: tr('fin_time_hours'), onChanged: () => setState(() {}))),
                  const SizedBox(width: 12),
                  Expanded(child: _NumberField(controller: _minutes, label: tr('fin_time_minutes'), onChanged: () => setState(() {}))),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final q in const [15, 30, 60, 120])
                    ActionChip(
                      label: Text(q < 60 ? trf('fin_time_plus_min', {'n': q}) : trf('fin_time_plus_h', {'n': q ~/ 60})),
                      onPressed: () => _addQuick(q),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(tr('fin_time_midnight'), style: TextStyle(color: c.muted, fontSize: 12)),
      ],
    );
  }

  Widget _zones() {
    final c = context.monova;
    final today = DateTime.now();
    final converted = convertZone(_mins(_zoneTime), _fromZone, _toZone, DateTime(today.year, today.month, today.day));
    final fromOffset = offsetLabelFor(_fromZone, today);
    final toOffset = offsetLabelFor(_toZone, today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ResultCard(
          label: trf('fin_time_in_zone', {'zone': zoneLabel(_toZone)}),
          value: clockText(converted.minutes),
          note: converted.days == 0 ? tr('fin_time_same_day') : dayShiftText(converted.days),
        ),
        const SizedBox(height: 12),
        _ZoneCard(label: tr('fin_unit_from'), zone: _fromZone, offset: fromOffset, onTap: () => _pickZone(true)),
        const SizedBox(height: 8),
        Center(
          child: IconButton.filledTonal(
            tooltip: tr('fin_time_swap_zones'),
            onPressed: () => setState(() {
              final t = _fromZone;
              _fromZone = _toZone;
              _toZone = t;
            }),
            icon: const Icon(Icons.swap_vert_rounded),
          ),
        ),
        _ZoneCard(label: tr('fin_unit_to'), zone: _toZone, offset: toOffset, onTap: () => _pickZone(false)),
        const SizedBox(height: 12),
        _TimeCard(label: trf('fin_time_in_zone', {'zone': zoneLabel(_fromZone)}), time: _zoneTime, onTap: () => _pick(_zoneTime, (t) => _zoneTime = t)),
        const SizedBox(height: 10),
        Text(
          trf('fin_time_dst', {'from': _fromZone.split('/').last, 'fromOffset': fromOffset, 'to': _toZone.split('/').last, 'toOffset': toOffset}),
          style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }
}

/// The big answer at the top of each mode.
class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.label, required this.value, this.note});

  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [c.accentStart, c.accentEnd]),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w800, height: 1.1)),
          if (note != null) ...[
            const SizedBox(height: 6),
            Text(note!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }
}

/// A tappable time, large, in a card.
class _TimeCard extends StatelessWidget {
  const _TimeCard({required this.label, required this.time, required this.onTap});

  final String label;
  final TimeOfDay time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Material(
      color: c.raised,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(time.format(context), style: TextStyle(color: c.ink, fontSize: 24, fontWeight: FontWeight.w800)),
                  ),
                  Icon(Icons.schedule_rounded, color: c.accentStart),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A time zone chosen from the full list. Shows its city, region and current offset.
class _ZoneCard extends StatelessWidget {
  const _ZoneCard({required this.label, required this.zone, required this.offset, required this.onTap});

  final String label;
  final String zone;
  final String offset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Material(
      color: c.raised,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
          child: Row(
            children: [
              Icon(Icons.public_rounded, color: c.accentStart),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w600)),
                    Text(zoneLabel(zone), style: TextStyle(color: c.ink, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              Text(offset, style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
              Icon(Icons.expand_more_rounded, color: c.muted),
            ],
          ),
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

/// Searchable list of every time zone in the bundled database. Returns the chosen zone name, or null.
Future<String?> showZonePicker(BuildContext context, String current) {
  final day = DateTime.now();
  return showModalBottomSheet<String>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) {
      final all = timeZoneNames();
      final query = TextEditingController();
      return StatefulBuilder(
        builder: (ctx, setSheet) {
          final q = query.text.trim().toLowerCase();
          final shown = [
            for (final z in all)
              if (q.isEmpty || zoneLabel(z).toLowerCase().contains(q)) z,
          ];
          return SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.8,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    controller: query,
                    autofocus: true,
                    decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: tr('fin_time_search')),
                    onChanged: (_) => setSheet(() {}),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: shown.length,
                    itemBuilder: (_, i) {
                      final z = shown[i];
                      final selected = z == current;
                      return ListTile(
                        title: Text(zoneLabel(z)),
                        subtitle: Text(z.replaceAll('_', ' ')),
                        trailing: Text(offsetLabelFor(z, day), style: const TextStyle(fontWeight: FontWeight.w600)),
                        selected: selected,
                        onTap: () => Navigator.pop(ctx, z),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
