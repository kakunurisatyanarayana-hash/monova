import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/calc_ui.dart';
import '../../core/local_store.dart';
import '../../core/panchang/calendar.dart';
import '../../core/panchang/daily.dart';
import '../../core/panchang/elements.dart';
import '../../core/panchang/festivals/archive.dart';
import '../../core/panchang/festivals/engine.dart';
import '../../core/panchang/festivals/photos.dart';
import '../../core/panchang/festivals/rules.dart';
import '../../core/theme.dart';
import '../../shared/calendar_nav.dart';

/// Festival icons, chosen by what the day is. Fasting and moon days use a different colour from festivals.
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

/// Fasting and moon days: small markers, and left out of the festival list.
const _tithiOnly = {'ekadashi', 'purnima', 'amavasya', 'pradosham', 'sankashti_chaturthi', 'masik_shivaratri'};

const _weekdays = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const _monthShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Location used until the regional profile (P5) and location choice (P6) exist.
const panchangLocation = PanchangLocation(
  name: 'Hyderabad',
  latDeg: 17.385,
  lonDeg: 78.4867,
  utcOffset: Duration(hours: 5, minutes: 30),
);

const _notesKey = 'panchang_notes';

class _DayInfo {
  const _DayInfo(this.panchang, this.hindu);
  final DailyPanchang panchang;
  final HinduDate hindu;
}

/// Hindu calendar and Panchang: a month grid with festival markers, notes per day, and the Panchang for the chosen day.
class PanchangCalendarScreen extends StatefulWidget {
  const PanchangCalendarScreen({super.key});

  @override
  State<PanchangCalendarScreen> createState() => _PanchangCalendarScreenState();
}

class _PanchangCalendarScreenState extends State<PanchangCalendarScreen> {
  /// Festival months computed this session. The device cache keeps them for the next visit, so they load offline.
  static final Map<String, List<FestivalOccurrence>> _memory = {};

  late DateTime _month; // UTC, first of the month shown
  late DateTime _selected; // UTC midnight of the chosen civil date
  late Future<List<FestivalOccurrence>> _monthFuture;
  late Future<_DayInfo?> _dayFuture;
  final _noteController = TextEditingController();
  Map<String, String> _notes = {};

  @override
  void initState() {
    super.initState();
    _selected = _today();
    _month = DateTime.utc(_selected.year, _selected.month, 1);
    _monthFuture = _loadMonth(_month);
    _dayFuture = _loadDay(_selected);
    _loadNotes();
    _noteController.text = _notes[_dayKey(_selected)] ?? '';
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  static DateTime _today() {
    final local = DateTime.now().toUtc().add(panchangLocation.utcOffset);
    return DateTime.utc(local.year, local.month, local.day);
  }

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// One month of festivals. Order: this session's memory, the shipped archive for the year (works offline),
  /// the device cache, then the astronomy. Each step is skipped if its rules fingerprint does not match.
  static Future<List<FestivalOccurrence>> _loadMonth(DateTime m) async {
    final fp = FestivalArchive.rulesFingerprint();
    final key = 'panchang_fest_${m.year}_${m.month}_$fp';
    final mem = _memory[key];
    if (mem != null) return mem;

    try {
      final raw = await rootBundle.loadString(FestivalArchive.assetPath(m.year));
      final list = FestivalArchive.monthFromYear(raw, year: m.year, month: m.month);
      if (list != null) {
        _memory[key] = list;
        return list;
      }
    } catch (_) {
      // No shipped archive for this year. Fall through to the device cache.
    }

    final store = await LocalStore.open();
    final raw = store.readText(key);
    if (raw != null) {
      try {
        final list = FestivalArchive.decodeOccurrences(raw);
        _memory[key] = list;
        return list;
      } catch (_) {
        // A damaged cache entry is ignored and recalculated below.
      }
    }
    final list = FestivalEngine.forRange(
      from: DateTime.utc(m.year, m.month, 1),
      to: DateTime.utc(m.year, m.month + 1, 1),
      location: panchangLocation,
    );
    _memory[key] = list;
    await store.writeText(key, FestivalArchive.encodeOccurrences(list));
    return list;
  }

  static Future<_DayInfo?> _loadDay(DateTime d) {
    return Future(() {
      final p = PanchangCalculator.forDate(d, panchangLocation);
      if (p == null) return null;
      return _DayInfo(p, HinduCalendar.dateOf(p, panchangLocation));
    });
  }

  Future<void> _loadNotes() async {
    final store = await LocalStore.open();
    final items = store.readList(_notesKey);
    if (!mounted) return;
    setState(() {
      _notes = {for (final i in items) i['date'] as String: i['text'] as String};
      _noteController.text = _notes[_dayKey(_selected)] ?? '';
    });
  }

  Future<void> _saveNote() async {
    final text = _noteController.text.trim();
    final key = _dayKey(_selected);
    final store = await LocalStore.open();
    final items = store
        .readList(_notesKey)
        .where((i) => i['date'] != key)
        .toList();
    if (text.isNotEmpty) items.add({'date': key, 'text': text});
    await store.writeList(_notesKey, items);
    if (!mounted) return;
    setState(() {
      if (text.isEmpty) {
        _notes.remove(key);
      } else {
        _notes[key] = text;
      }
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(text.isEmpty ? 'Note removed' : 'Note saved')),
      );
    }
  }

  void _select(DateTime d) {
    final monthChanged = d.year != _month.year || d.month != _month.month;
    setState(() {
      _selected = d;
      _dayFuture = _loadDay(d);
      _noteController.text = _notes[_dayKey(d)] ?? '';
      if (monthChanged) {
        _month = DateTime.utc(d.year, d.month, 1);
        _monthFuture = _loadMonth(_month);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return CalcPage(
      title: 'Hindu calendar',
      maxWidth: 440,
      children: [
        Text(
          'Hyderabad, IST. Festival dates are unverified until checked against a printed Panchangam.',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 11),
        ),
        const SizedBox(height: 4),
        MonthYearNav(
          month: _month,
          onPicked: (d) => _select(DateTime.utc(d.year, d.month, d.day)),
          onToday: () => _select(_today()),
        ),
        FutureBuilder<List<FestivalOccurrence>>(
          future: _monthFuture,
          builder: (context, snap) {
            if (snap.hasError) return _error('Could not calculate the festivals: ${snap.error}');
            final festivals = snap.data ?? const <FestivalOccurrence>[];
            final loading = !snap.hasData;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (loading) const LinearProgressIndicator(minHeight: 2),
                _grid(context, festivals),
                _dayCard(context, festivals),
                if (!loading) _monthFestivals(context, festivals),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _error(String text) => CalcCard(child: Text(text));

  Widget _grid(BuildContext context, List<FestivalOccurrence> festivals) {
    final scheme = Theme.of(context).colorScheme;
    final byDay = <int, List<FestivalOccurrence>>{};
    for (final o in festivals) {
      byDay.putIfAbsent(o.civilDate.millisecondsSinceEpoch, () => []).add(o);
    }
    final daysInMonth = DateTime.utc(_month.year, _month.month + 1, 0).day;
    final leading = _month.weekday % 7; // Sunday is the first column
    final today = _today();
    final c = context.monova;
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
            hasNote: _notes.containsKey(_dayKey(d)),
            scheme: scheme,
          );
        }(),
    ];
    return CalcCard(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
      child: GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
        childAspectRatio: 1.0,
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
    required bool hasNote,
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
    final tip = _tooltip(d, festivals, hasNote);
    return Tooltip(
      message: tip,
      waitDuration: const Duration(milliseconds: 300),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _select(d),
        child: Container(
          decoration: BoxDecoration(
            color: selected ? scheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: isToday && !selected ? Border.all(color: scheme.primary, width: 1.5) : null,
          ),
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${d.day}', style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 2),
                    if (shown == null)
                      const SizedBox(height: 22)
                    else
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected ? scheme.onPrimary.withValues(alpha: 0.2) : markerColor.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(festivalIcon(shown.rule.id), size: 15, color: selected ? scheme.onPrimary : markerColor),
                      ),
                  ],
                ),
              ),
              if (hasNote)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: selected ? scheme.onPrimary : scheme.secondary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _tooltip(DateTime d, List<FestivalOccurrence> festivals, bool hasNote) {
    final lines = <String>['${_weekdays[d.weekday % 7]}, ${d.day} ${_monthShort[d.month - 1]}'];
    for (final f in festivals) {
      lines.add(f.rule.name);
    }
    if (hasNote) lines.add('Has a note');
    return lines.join('\n');
  }

  Widget _dayCard(BuildContext context, List<FestivalOccurrence> festivals) {
    final c = context.monova;
    final d = _selected;
    final dayFestivals = [for (final o in festivals) if (o.civilDate == d) o];
    return FutureBuilder<_DayInfo?>(
      future: _dayFuture,
      builder: (context, snap) {
        if (snap.hasError) return _error('Could not calculate this day: ${snap.error}');
        if (!snap.hasData) {
          return CalcCard(child: Text('Calculating the Panchang…', style: TextStyle(color: c.muted)));
        }
        final info = snap.data;
        return CalcCard(
          padding: const EdgeInsets.all(14),
          child: info == null
              ? Text('The Sun does not rise on this date here, so no Panchang is shown.', style: TextStyle(color: c.muted))
              : _dayBody(context, info, dayFestivals),
        );
      },
    );
  }

  Widget _dayBody(BuildContext context, _DayInfo info, List<FestivalOccurrence> dayFestivals) {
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
    final mainFestivals = [for (final f in dayFestivals) if (!_tithiOnly.contains(f.rule.id)) f];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Festival banner, or a plain date header on ordinary days.
        if (mainFestivals.isNotEmpty) _festivalBanner(context, mainFestivals, d),
        Row(
          children: [
            Text('${d.day}', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: c.ink, height: 1)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${_weekdays[d.weekday % 7]}\n${_monthShort[d.month - 1]} ${d.year}',
                style: TextStyle(color: c.muted, height: 1.2, fontSize: 13),
              ),
            ),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(12)),
                child: Text(
                  '${h.amantaName} · ${h.paksha}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${p.vara} · Vikram ${h.vikramSamvat} · Shaka ${h.shakaSamvat}',
          style: TextStyle(color: c.muted, fontSize: 11),
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          childAspectRatio: 3.6,
          children: [for (final t in tiles) _tile(context, t.$1, t.$2)],
        ),
        const SizedBox(height: 10),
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
        const SizedBox(height: 12),
        _notesEditor(context),
      ],
    );
  }

  /// Festival highlight: the bundled photo with its credit when there is one, otherwise a gradient with the festival icon.
  Widget _festivalBanner(BuildContext context, List<FestivalOccurrence> festivals, DateTime d) {
    final c = context.monova;
    final first = festivals.first.rule.id;
    final photo = festivalPhotos[first];
    final names = [for (final f in festivals) f.rule.name].join(' · ');
    final subtitle = '${_weekdays[d.weekday % 7]}, ${d.day} ${_monthShort[d.month - 1]} ${d.year} · dates unverified';
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(names, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
        Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ],
    );
    final box = BorderRadius.circular(16);
    if (photo != null) {
      return ClipRRect(
        borderRadius: box,
        child: SizedBox(
          height: 150,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(photo.asset, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(decoration: BoxDecoration(gradient: c.aurora))),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black.withValues(alpha: 0.75)],
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: text,
              ),
              Positioned(
                right: 8,
                top: 6,
                child: Text(photo.credit, style: const TextStyle(color: Colors.white70, fontSize: 9)),
              ),
            ],
          ),
        ),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(gradient: c.aurora, borderRadius: box),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: Colors.white.withValues(alpha: 0.25),
            child: Icon(festivalIcon(first), size: 26, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(child: text),
        ],
      ),
    );
  }

  Widget _notesEditor(BuildContext context) {
    final c = context.monova;
    final saved = _notes.containsKey(_dayKey(_selected));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Note for this day', style: TextStyle(fontWeight: FontWeight.w700, color: c.ink)),
        const SizedBox(height: 6),
        TextField(
          controller: _noteController,
          maxLines: 3,
          minLines: 1,
          decoration: InputDecoration(
            hintText: 'Puja plans, fasting, reminders for this day',
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (saved)
              TextButton(
                onPressed: () {
                  _noteController.clear();
                  _saveNote();
                },
                child: const Text('Delete note'),
              ),
            FilledButton(onPressed: _saveNote, child: const Text('Save note')),
          ],
        ),
      ],
    );
  }

  Widget _monthFestivals(BuildContext context, List<FestivalOccurrence> festivals) {
    final c = context.monova;
    final scheme = Theme.of(context).colorScheme;
    final inMonth = [for (final o in festivals) if (!_tithiOnly.contains(o.rule.id)) o];
    if (inMonth.isEmpty) return const SizedBox.shrink();
    return CalcCard(
      title: 'Festivals in ${monthLongLabel(_month.month)}',
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
      child: Column(
        children: [
          for (final o in inMonth)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _select(o.civilDate),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Icon(festivalIcon(o.rule.id), size: 18, color: scheme.primary),
                    const SizedBox(width: 10),
                    Expanded(child: Text(o.rule.name, style: TextStyle(color: c.ink, fontWeight: FontWeight.w600, fontSize: 13))),
                    Text('${o.civilDate.day} ${_monthShort[o.civilDate.month - 1]}',
                        style: TextStyle(color: c.muted, fontSize: 12)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  String monthLongLabel(int m) => monthLongNames[m - 1];

  Widget _tile(BuildContext context, String label, String value) {
    final c = context.monova;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.glassFill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: c.muted, fontSize: 10)),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.ink, fontWeight: FontWeight.w700, fontSize: 12)),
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
