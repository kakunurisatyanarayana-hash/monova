import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/calc_ui.dart';
import '../../core/i18n.dart';
import '../../core/local_store.dart';
import '../../core/theme.dart';
import '../../core/time_calc.dart';
import 'time_calculator_screen.dart' show showZonePicker;

const _clocksKey = 'monova.world_clocks';
const _maxClocks = 5;

/// Five live clocks at most, each in its own zone, ticking every second. Daylight saving is applied.
/// The zones are kept on this phone. Works offline.
class WorldClocksScreen extends StatefulWidget {
  const WorldClocksScreen({super.key});

  @override
  State<WorldClocksScreen> createState() => _WorldClocksScreenState();
}

class _WorldClocksScreenState extends State<WorldClocksScreen> {
  static const _defaults = ['Asia/Kolkata', 'America/New_York', 'America/Los_Angeles', 'Europe/London', 'Asia/Dubai'];

  final _now = ValueNotifier<DateTime>(DateTime.now());
  Timer? _timer;
  List<String> _zones = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    initTimeZones();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _now.value = DateTime.now());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _now.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final store = await LocalStore.open();
    final saved = [
      for (final row in store.readList(_clocksKey))
        if (row['zone'] is String) row['zone'] as String,
    ];
    if (!mounted) return;
    setState(() {
      _zones = saved.isEmpty ? [..._defaults] : saved;
      _loaded = true;
    });
  }

  Future<void> _save() async {
    final store = await LocalStore.open();
    await store.writeList(_clocksKey, [for (final z in _zones) {'zone': z}]);
  }

  Future<void> _add() async {
    final chosen = await showZonePicker(context, '');
    if (chosen == null || _zones.contains(chosen) || _zones.length >= _maxClocks) return;
    setState(() => _zones = [..._zones, chosen]);
    _save();
  }

  Future<void> _change(int i) async {
    final chosen = await showZonePicker(context, _zones[i]);
    if (chosen == null || _zones.contains(chosen)) return;
    setState(() => _zones = [..._zones]..[i] = chosen);
    _save();
  }

  void _remove(int i) {
    setState(() => _zones = [..._zones]..removeAt(i));
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return CalcPage(
      title: tr('fin_clock_title'),
      children: [
        Text(
          trf('fin_clock_hint', {'max': _maxClocks}),
          style: TextStyle(color: c.muted, fontSize: 13),
        ),
        const SizedBox(height: 12),
        if (!_loaded)
          const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
        else ...[
          for (var i = 0; i < _zones.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ClockCard(
                zone: _zones[i],
                now: _now,
                onTap: () => _change(i),
                onRemove: () => _remove(i),
              ),
            ),
          if (_zones.length < _maxClocks)
            OutlinedButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add_rounded),
              label: Text(tr('fin_clock_add')),
            ),
        ],
      ],
    );
  }
}

/// One live clock: the city, the time with seconds, the date, and how far it is from this phone.
class _ClockCard extends StatelessWidget {
  const _ClockCard({required this.zone, required this.now, required this.onTap, required this.onRemove});

  final String zone;
  final ValueListenable<DateTime> now;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  static String _two(int n) => n.toString().padLeft(2, '0');
  static final _date = DateFormat('EEE, d MMM yyyy');

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return ValueListenableBuilder<DateTime>(
      valueListenable: now,
      builder: (context, instant, _) {
        final t = tz.TZDateTime.from(instant.toUtc(), tz.getLocation(zone));
        final day = t.hour >= 6 && t.hour < 18;
        final diff = t.timeZoneOffset.inMinutes - instant.timeZoneOffset.inMinutes;
        final vsPhone = diff == 0
            ? tr('fin_clock_same')
            : trf(diff > 0 ? 'fin_clock_ahead' : 'fin_clock_behind', {'diff': formatMinutes(diff.abs())});
        return Material(
          color: c.raised,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: c.border)),
              child: Row(
                children: [
                  Icon(day ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined, color: c.accentStart),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(zoneLabel(zone), style: TextStyle(color: c.ink, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 2),
                        Text(
                          '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}',
                          style: TextStyle(color: c.ink, fontSize: 30, fontWeight: FontWeight.w800, fontFeatures: const [FontFeature.tabularFigures()]),
                        ),
                        Text(_date.format(t), style: TextStyle(color: c.muted, fontSize: 12)),
                        const SizedBox(height: 2),
                        Text('${offsetLabelFor(zone, instant)} · $vsPhone', style: TextStyle(color: c.muted, fontSize: 12)),
                      ],
                    ),
                  ),
                  IconButton(tooltip: tr('fin_clock_remove'), onPressed: onRemove, icon: Icon(Icons.close_rounded, color: c.muted)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
