import 'package:flutter/material.dart';

import '../../core/calc_ui.dart';
import '../../core/panchang/calendar.dart';
import '../../core/panchang/daily.dart';
import '../../core/panchang/elements.dart';
import '../../core/panchang/festivals/engine.dart';
import '../../core/theme.dart';

/// Festival icons, chosen by what the day is. Fasting days and moon days use a different colour from festivals.
IconData festivalIcon(String id) {
  switch (id) {
    case 'ugadi':
    case 'gudi_padwa':
      return Icons.eco_rounded;
    case 'ram_navami':
      return Icons.stars_rounded;
    case 'hanuman_jayanti':
      return Icons.fitness_center_rounded;
    case 'buddha_purnima':
      return Icons.spa_rounded;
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
    case 'govardhan_puja':
      return Icons.landscape_rounded;
    case 'chhath':
      return Icons.wb_sunny_rounded;
    case 'karva_chauth':
      return Icons.favorite_rounded;
    case 'kartika_purnima':
      return Icons.brightness_7_rounded;
    case 'vasant_panchami':
      return Icons.local_florist_rounded;
    case 'maha_shivaratri':
      return Icons.bedtime_rounded;
    case 'holi':
      return Icons.palette_rounded;
    case 'makar_sankranti':
      return Icons.wb_sunny_rounded;
    case 'ratha_saptami':
      return Icons.wb_sunny_outlined;
    case 'vaikuntha_ekadashi':
      return Icons.temple_hindu_rounded;
    case 'dattatreya_jayanti':
      return Icons.auto_stories_rounded;
    case 'kalabhairav_jayanti':
      return Icons.bolt_rounded;
    case 'mahalaya_amavasya':
      return Icons.emoji_nature_rounded;
    case 'ekadashi':
      return Icons.no_meals_rounded;
    case 'purnima':
      return Icons.brightness_2_rounded;
    case 'amavasya':
      return Icons.brightness_3_rounded;
    case 'pradosham':
      return Icons.nights_stay_rounded;
    case 'sankashti_chaturthi':
      return Icons.bedtime_outlined;
    case 'masik_shivaratri':
      return Icons.bedtime_rounded;
    default:
      return Icons.event_rounded;
  }
}

/// Days of fasting or moon phase: shown as small markers, and left out of the festival list.
const _tithiOnly = {'ekadashi', 'purnima', 'amavasya', 'pradosham', 'sankashti_chaturthi', 'masik_shivaratri'};

const _weekdays = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// Location used until the regional profile (P5) and location choice (P6) exist.
const panchangLocation = PanchangLocation(
  name: 'Hyderabad',
  latDeg: 17.385,
  lonDeg: 78.4867,
  utcOffset: Duration(hours: 5, minutes: 30),
);

/// Hindu calendar and Panchang: a month grid with festival markers, and the Panchang for the chosen day.
class PanchangCalendarScreen extends StatefulWidget {
  const PanchangCalendarScreen({super.key});

  @override
  State<PanchangCalendarScreen> createState() => _PanchangCalendarScreenState();
}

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
    _select(m);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return CalcPage(
      title: 'Hindu calendar',
      maxWidth: 560,
      children: [
        Text(
          'Hyderabad, IST. Festival dates are unverified until checked against a printed Panchangam.',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 12),
        ),
        const SizedBox(height: 8),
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
                _monthFestivals(context, all),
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
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: c.ink),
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
        Center(child: Text(w, style: TextStyle(color: c.muted, fontWeight: FontWeight.w700, fontSize: 11))),
      for (var i = 0; i < leading; i++) const SizedBox.shrink(),
      for (var day = 1; day <= daysInMonth; day++)
        () {
          final d = DateTime.utc(_month.year, _month.month, day);
          return _dayCell(
            context,
            d,
            byDay[d.millisecondsSinceEpoch] ?? const [],
            selected: d == _selected,
            isToday: d == today,
            scheme: scheme,
          );
        }(),
    ];
    return CalcCard(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
      child: GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
        childAspectRatio: 1.15,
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
    final fg = selected ? scheme.onPrimary : c.ink;
    FestivalOccurrence? main;
    for (final f in festivals) {
      if (!_tithiOnly.contains(f.rule.id)) {
        main = f;
        break;
      }
    }
    final shown = main ?? (festivals.isNotEmpty ? festivals.first : null);
    final markerColor = shown == null
        ? Colors.transparent
        : _tithiOnly.contains(shown.rule.id)
            ? scheme.tertiary
            : scheme.primary;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _select(d),
      child: Container(
        decoration: BoxDecoration(
          color: selected ? scheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: isToday && !selected ? Border.all(color: scheme.primary, width: 1.5) : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('${d.day}', style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 2),
            if (shown == null)
              const SizedBox(height: 18)
            else
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? scheme.onPrimary.withValues(alpha: 0.2) : markerColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(festivalIcon(shown.rule.id), size: 14, color: selected ? scheme.onPrimary : markerColor),
              ),
          ],
        ),
      ),
    );
  }

  Widget _selectedDay(BuildContext context, List<FestivalOccurrence> all) {
    final c = context.monova;
    final d = _selected;
    final festivals = [for (final o in all) if (o.civilDate == d) o];
    return FutureBuilder<_DayInfo?>(
      future: _dayFuture,
      builder: (context, snap) {
        if (snap.hasError) return _error('Could not calculate this day: ${snap.error}');
        if (!snap.hasData) return _loading('Calculating the Panchang…');
        final info = snap.data;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CalcCard(
              padding: const EdgeInsets.all(14),
              child: info == null
                  ? Text('The Sun does not rise on this date here, so no Panchang is shown.',
                      style: TextStyle(color: c.muted))
                  : _dayBody(context, info, festivals),
            ),
          ],
        );
      },
    );
  }

  Widget _dayBody(BuildContext context, _DayInfo info, List<FestivalOccurrence> festivals) {
    final c = context.monova;
    final scheme = Theme.of(context).colorScheme;
    final p = info.panchang;
    final h = info.hindu;
    final d = _selected;
    final tiles = <(String, String)>[
      ('Tithi', '${Elements.tithiName(h.tithi)} · till ${_till(p.tithis)}'),
      ('Nakshatra', '${_first(p.nakshatras)} · till ${_till(p.nakshatras)}'),
      ('Yoga', '${_first(p.yogas)} · till ${_till(p.yogas)}'),
      ('Karana', '${_first(p.karanas)} · till ${_till(p.karanas)}'),
      ('Sunrise', _hm(p.sunrise, p)),
      ('Sunset', _hm(p.sunset, p)),
      ('Moonrise', p.moonrise == null ? '–' : _hm(p.moonrise!, p)),
      ('Moonset', p.moonset == null ? '–' : _hm(p.moonset!, p)),
    ];
    const muhurtaOrder = ['Brahma Muhurtham', 'Abhijit Muhurtham', 'Rahu Kalam', 'Yamagandam', 'Gulika Kalam'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('${d.day}', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: c.ink, height: 1)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${_weekdays[d.weekday % 7]}\n${_months[d.month - 1]} ${d.year}',
                style: TextStyle(color: c.muted, height: 1.25),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(12)),
              child: Text(
                '${h.amantaName} · ${h.paksha}',
                style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700, fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Vara ${p.vara} · Vikram ${h.vikramSamvat} · Shaka ${h.shakaSamvat}',
          style: TextStyle(color: c.muted, fontSize: 12),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 3.1,
          children: [for (final t in tiles) _tile(context, t.$1, t.$2)],
        ),
        const SizedBox(height: 12),
        Text('Festivals', style: TextStyle(fontWeight: FontWeight.w700, color: c.ink)),
        const SizedBox(height: 6),
        if (festivals.isEmpty)
          Text('None on this day.', style: TextStyle(color: c.muted, fontSize: 13))
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in festivals)
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: Icon(festivalIcon(f.rule.id), size: 16, color: scheme.primary),
                  label: Text(
                    f.rule.name + (f.ambiguous ? ' (check)' : ''),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 12),
        Text('Muhurtas', style: TextStyle(fontWeight: FontWeight.w700, color: c.ink)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final k in muhurtaOrder)
              if (p.muhurtas[k] != null)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    '${k.replaceAll(' Muhurtham', '').replaceAll(' Kalam', '')} '
                    '${_hm(p.muhurtas[k]!.start, p)}–${_hm(p.muhurtas[k]!.end, p)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
          ],
        ),
      ],
    );
  }

  Widget _monthFestivals(BuildContext context, List<FestivalOccurrence> all) {
    final c = context.monova;
    final scheme = Theme.of(context).colorScheme;
    final inMonth = [
      for (final o in all)
        if (o.civilDate.year == _month.year && o.civilDate.month == _month.month && !_tithiOnly.contains(o.rule.id)) o,
    ];
    if (inMonth.isEmpty) return const SizedBox.shrink();
    return CalcCard(
      title: 'Festivals in ${_months[_month.month - 1]}',
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Column(
        children: [
          for (final o in inMonth)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _select(o.civilDate),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(festivalIcon(o.rule.id), size: 18, color: scheme.primary),
                    const SizedBox(width: 10),
                    Expanded(child: Text(o.rule.name, style: TextStyle(color: c.ink, fontWeight: FontWeight.w600))),
                    Text(
                      '${o.civilDate.day} ${_months[o.civilDate.month - 1].substring(0, 3)}',
                      style: TextStyle(color: c.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, String label, String value) {
    final c = context.monova;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.glassFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: c.muted, fontSize: 11)),
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.ink, fontWeight: FontWeight.w700, fontSize: 13)),
        ],
      ),
    );
  }

  static String _first(List<ElementPeriod> l) => l.isEmpty ? '–' : l.first.name;

  static String _till(List<ElementPeriod> l) {
    if (l.isEmpty) return '–';
    final t = l.first.end.add(panchangLocation.utcOffset);
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  static String _hm(DateTime utc, DailyPanchang p) {
    final t = utc.add(p.location.utcOffset);
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }
}
