import 'package:flutter/material.dart';

import '../../core/calc_ui.dart';
import '../../core/panchang/calendar.dart';
import '../../core/panchang/daily.dart';
import '../../core/panchang/elements.dart';
import '../../core/panchang/festivals/engine.dart';
import '../../core/panchang/festivals/rules.dart';
import '../../core/theme.dart';

/// Icon for each festival. Icons are chosen by the festival's nature, not by date.
IconData festivalIcon(String id) {
  switch (id) {
    case 'ugadi':
    case 'gudi_padwa':
      return Icons.eco_rounded;
    case 'ram_navami':
      return Icons.stars_rounded;
    case 'hanuman_jayanti':
      return Icons.fitness_center_rounded;
    case 'akshaya_tritiya':
      return Icons.diamond_rounded;
    case 'narasimha_jayanti':
      return Icons.pets_rounded;
    case 'guru_purnima':
      return Icons.school_rounded;
    case 'nag_panchami':
      return Icons.waves_rounded;
    case 'raksha_bandhan':
      return Icons.volunteer_activism_rounded;
    case 'janmashtami':
      return Icons.child_care_rounded;
    case 'ganesh_chaturthi':
      return Icons.celebration_rounded;
    case 'navaratri':
      return Icons.local_fire_department_rounded;
    case 'durga_ashtami':
      return Icons.shield_rounded;
    case 'vijayadashami':
      return Icons.emoji_events_rounded;
    case 'dhanteras':
      return Icons.savings_rounded;
    case 'deepavali':
      return Icons.lightbulb_rounded;
    case 'bhai_dooj':
      return Icons.people_rounded;
    case 'kartika_purnima':
      return Icons.brightness_7_rounded;
    case 'maha_shivaratri':
    case 'masik_shivaratri':
      return Icons.bedtime_rounded;
    case 'holi':
      return Icons.palette_rounded;
    case 'makar_sankranti':
      return Icons.wb_sunny_rounded;
    case 'ratha_saptami':
      return Icons.wb_sunny_outlined;
    case 'ekadashi':
      return Icons.self_improvement_rounded;
    case 'purnima':
      return Icons.brightness_2_rounded;
    case 'amavasya':
      return Icons.dark_mode_rounded;
    case 'pradosham':
      return Icons.wb_twilight_rounded;
    case 'sankashti_chaturthi':
      return Icons.bedtime_outlined;
    default:
      return Icons.event_rounded;
  }
}

const _weekdays = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// Hindu calendar and Panchang: a month grid with festival icons, and the Panchang for the chosen day.
class PanchangCalendarScreen extends StatefulWidget {
  const PanchangCalendarScreen({super.key});

  @override
  State<PanchangCalendarScreen> createState() => _PanchangCalendarScreenState();
}

/// Location used until the regional profile (P5) and location choice (P6) exist.
const panchangLocation = PanchangLocation(
  name: 'Hyderabad',
  latDeg: 17.385,
  lonDeg: 78.4867,
  utcOffset: Duration(hours: 5, minutes: 30),
);

class _DayInfo {
  const _DayInfo(this.panchang, this.hindu);
  final DailyPanchang panchang;
  final HinduDate hindu;
}

class _PanchangCalendarScreenState extends State<PanchangCalendarScreen> {
  static final Map<int, Future<List<FestivalOccurrence>>> _yearCache = {};

  late DateTime _month; // UTC, first of the month shown
  late DateTime _selected; // UTC midnight of the chosen civil date
  late Future<List<FestivalOccurrence>> _yearFuture;
  late Future<_DayInfo?> _dayFuture;

  @override
  void initState() {
    super.initState();
    _selected = _today();
    _month = DateTime.utc(_selected.year, _selected.month, 1);
    _yearFuture = _loadYear(_selected.year);
    _dayFuture = _loadDay(_selected);
  }

  static DateTime _today() {
    final local = DateTime.now().toUtc().add(panchangLocation.utcOffset);
    return DateTime.utc(local.year, local.month, local.day);
  }

  /// The festival engine scans a whole year once and keeps it. It is heavy, so it runs after the frame is drawn.
  static Future<List<FestivalOccurrence>> _loadYear(int year) {
    return _yearCache.putIfAbsent(
      year,
      () => Future(() => FestivalEngine.forYear(year: year, location: panchangLocation)),
    );
  }

  static Future<_DayInfo?> _loadDay(DateTime d) {
    return Future(() {
      final p = PanchangCalculator.forDate(d, panchangLocation);
      if (p == null) return null;
      return _DayInfo(p, HinduCalendar.dateOf(p, panchangLocation));
    });
  }

  void _select(DateTime d) {
    setState(() {
      _selected = d;
      _dayFuture = _loadDay(d);
      if (d.month != _month.month || d.year != _month.year) {
        _month = DateTime.utc(d.year, d.month, 1);
        _yearFuture = _loadYear(d.year);
      }
    });
  }

  void _shiftMonth(int delta) {
    final m = DateTime.utc(_month.year, _month.month + delta, 1);
    _select(DateTime.utc(m.year, m.month, 1));
  }

  @override
  Widget build(BuildContext context) {
    return CalcPage(
      title: 'Hindu calendar',
      maxWidth: 560,
      children: [
        CalcCard(
          child: Text(
            'Panchang and festival dates are calculated from the astronomy for ${panchangLocation.name} (IST). '
            'Festival dates are not yet checked against a printed Panchangam, so confirm before a puja.',
            style: TextStyle(color: context.monova.muted, fontSize: 12),
          ),
        ),
        FutureBuilder<List<FestivalOccurrence>>(
          future: _yearFuture,
          builder: (context, snap) {
            if (snap.hasError) return _error('Could not calculate the festivals: ${snap.error}');
            if (!snap.hasData) return _loading('Calculating the year’s festivals…');
            final all = snap.data!;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _monthHeader(context),
                _grid(context, all),
                _selectedDay(context, all),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _loading(String text) => CalcCard(
        child: Row(
          children: [
            const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ],
        ),
      );

  Widget _error(String text) => CalcCard(child: Text(text));

  Widget _monthHeader(BuildContext context) {
    final c = context.monova;
    return Row(
      children: [
        IconButton(onPressed: () => _shiftMonth(-1), icon: const Icon(Icons.chevron_left_rounded)),
        Expanded(
          child: Text(
            '${_months[_month.month - 1]} ${_month.year}',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: c.ink),
          ),
        ),
        TextButton(onPressed: () => _select(_today()), child: const Text('Today')),
        IconButton(onPressed: () => _shiftMonth(1), icon: const Icon(Icons.chevron_right_rounded)),
      ],
    );
  }

  Widget _grid(BuildContext context, List<FestivalOccurrence> all) {
    final c = context.monova;
    final scheme = Theme.of(context).colorScheme;
    final byDay = <int, List<FestivalOccurrence>>{};
    for (final o in all) {
      byDay.putIfAbsent(o.civilDate.millisecondsSinceEpoch, () => []).add(o);
    }
    final daysInMonth = DateTime.utc(_month.year, _month.month + 1, 0).day;
    final leading = _month.weekday % 7; // Sunday is the first column
    final today = _today();
    final cells = <Widget>[
      for (final w in const ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
        Center(child: Text(w, style: TextStyle(color: c.muted, fontWeight: FontWeight.w700, fontSize: 12))),
      for (var i = 0; i < leading; i++) const SizedBox.shrink(),
      for (var day = 1; day <= daysInMonth; day++)
        _dayCell(
          context,
          DateTime.utc(_month.year, _month.month, day),
          byDay[DateTime.utc(_month.year, _month.month, day).millisecondsSinceEpoch] ?? const [],
          selected: DateTime.utc(_month.year, _month.month, day) == _selected,
          isToday: DateTime.utc(_month.year, _month.month, day) == today,
          scheme: scheme,
        ),
    ];
    return CalcCard(
      padding: const EdgeInsets.all(8),
      child: GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        childAspectRatio: 0.85,
        children: cells,
      ),
    );
  }

  Widget _dayCell(
    BuildContext context,
    DateTime d,
    List<FestivalOccurrence> festivals, {
    required bool selected,
    required bool isToday,
    required ColorScheme scheme,
  }) {
    final c = context.monova;
    final bg = selected ? scheme.primary : Colors.transparent;
    final fg = selected ? scheme.onPrimary : c.ink;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _select(d),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: isToday && !selected ? Border.all(color: scheme.primary) : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('${d.day}', style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
            if (festivals.isNotEmpty)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final f in festivals.take(2))
                    Icon(festivalIcon(f.rule.id), size: 12, color: selected ? scheme.onPrimary : scheme.primary),
                  if (festivals.length > 2)
                    Text('+${festivals.length - 2}', style: TextStyle(fontSize: 9, color: fg)),
                ],
              )
            else
              const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _selectedDay(BuildContext context, List<FestivalOccurrence> all) {
    final c = context.monova;
    final festivals = [for (final o in all) if (o.civilDate == _selected) o];
    final d = _selected;
    return FutureBuilder<_DayInfo?>(
      future: _dayFuture,
      builder: (context, snap) {
        final heading = CalcCard(
          child: Text(
            '${_weekdays[d.weekday % 7]}, ${d.day} ${_months[d.month - 1]} ${d.year}',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: c.ink),
          ),
        );
        if (snap.hasError) return Column(children: [heading, _error('Could not calculate this day: ${snap.error}')]);
        if (!snap.hasData) return Column(children: [heading, _loading('Calculating the Panchang…')]);
        final info = snap.data;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading,
            _festivalsCard(context, festivals),
            if (info == null)
              _error('The Sun does not rise on this date at this location, so no Panchang is shown.')
            else ...[
              _hinduDateCard(context, info),
              _panchangCard(context, info.panchang),
              _muhurtaCard(context, info.panchang),
            ],
            _monthFestivalsCard(context),
          ],
        );
      },
    );
  }

  Widget _festivalsCard(BuildContext context, List<FestivalOccurrence> festivals) {
    final c = context.monova;
    final scheme = Theme.of(context).colorScheme;
    if (festivals.isEmpty) {
      return CalcCard(title: 'Festivals', child: Text('No festivals on this day.', style: TextStyle(color: c.muted)));
    }
    return CalcCard(
      title: 'Festivals',
      child: Column(
        children: [
          for (final f in festivals)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                child: Icon(festivalIcon(f.rule.id), color: scheme.onPrimaryContainer),
              ),
              title: Text(f.rule.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                '${_observanceText(f.rule.observance)}'
                '${f.ambiguous ? ' · two possible days, check a Panchangam' : ''}'
                ' · unverified',
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _hinduDateCard(BuildContext context, _DayInfo info) {
    final h = info.hindu;
    return CalcCard(
      title: 'Hindu date',
      child: Column(
        children: [
          _row(context, 'Month (Amanta)', h.amantaName),
          _row(context, 'Month (Purnimanta)', h.purnimantaName),
          _row(context, 'Paksha', h.paksha),
          _row(context, 'Tithi at sunrise', Elements.tithiName(h.tithi)),
          _row(context, 'Vikram Samvat', '${h.vikramSamvat}'),
          _row(context, 'Shaka Samvat', '${h.shakaSamvat}'),
        ],
      ),
    );
  }

  Widget _panchangCard(BuildContext context, DailyPanchang p) {
    String name(List<ElementPeriod> l) => l.isEmpty ? '–' : '${l.first.name} till ${_hm(l.first.end, p)}';
    return CalcCard(
      title: 'Panchang',
      child: Column(
        children: [
          _row(context, 'Vara', p.vara),
          _row(context, 'Tithi', name(p.tithis)),
          _row(context, 'Nakshatra', name(p.nakshatras)),
          _row(context, 'Yoga', name(p.yogas)),
          _row(context, 'Karana', name(p.karanas)),
          _row(context, 'Sunrise', _hm(p.sunrise, p)),
          _row(context, 'Sunset', _hm(p.sunset, p)),
          _row(context, 'Moonrise', p.moonrise == null ? '–' : _hm(p.moonrise!, p)),
          _row(context, 'Moonset', p.moonset == null ? '–' : _hm(p.moonset!, p)),
        ],
      ),
    );
  }

  Widget _muhurtaCard(BuildContext context, DailyPanchang p) {
    const order = ['Brahma Muhurtham', 'Abhijit Muhurtham', 'Rahu Kalam', 'Yamagandam', 'Gulika Kalam'];
    return CalcCard(
      title: 'Muhurtas',
      child: Column(
        children: [
          for (final k in order)
            if (p.muhurtas[k] != null)
              _row(context, k, '${_hm(p.muhurtas[k]!.start, p)} – ${_hm(p.muhurtas[k]!.end, p)}'),
        ],
      ),
    );
  }

  Widget _monthFestivalsCard(BuildContext context) {
    final c = context.monova;
    return FutureBuilder<List<FestivalOccurrence>>(
      future: _yearFuture,
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final inMonth = [
          for (final o in snap.data!)
            if (o.civilDate.year == _month.year && o.civilDate.month == _month.month) o,
        ];
        if (inMonth.isEmpty) return const SizedBox.shrink();
        return CalcCard(
          title: 'Festivals this month',
          child: Column(
            children: [
              for (final o in inMonth)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(festivalIcon(o.rule.id), color: Theme.of(context).colorScheme.primary),
                  title: Text(o.rule.name),
                  subtitle: Text(
                    '${_weekdays[o.civilDate.weekday % 7]}, ${o.civilDate.day} ${_months[o.civilDate.month - 1]}',
                    style: TextStyle(color: c.muted, fontSize: 12),
                  ),
                  onTap: () => _select(o.civilDate),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, String k, String v) {
    final c = context.monova;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 2, child: Text(k, style: TextStyle(color: c.muted))),
          Expanded(flex: 3, child: Text(v, textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.w600, color: c.ink))),
        ],
      ),
    );
  }

  static String _hm(DateTime utc, DailyPanchang p) {
    final t = utc.add(p.location.utcOffset);
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  static String _observanceText(Observance o) {
    switch (o) {
      case Observance.sunrise:
        return 'Observed at sunrise';
      case Observance.madhyahna:
        return 'Observed at midday';
      case Observance.aparahna:
        return 'Observed in the afternoon';
      case Observance.pradosh:
        return 'Observed in pradosh (evening)';
      case Observance.nishita:
        return 'Observed at midnight';
      case Observance.moonrise:
        return 'Observed at moonrise';
    }
  }
}
