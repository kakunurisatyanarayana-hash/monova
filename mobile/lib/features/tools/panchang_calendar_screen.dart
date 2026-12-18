import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/calc_ui.dart';
import '../../core/local_store.dart';
import '../../core/notify.dart';
import '../../core/reminders.dart';
import '../../core/panchang/calendar.dart';
import '../../core/panchang/daily.dart';
import '../../core/panchang/elements.dart';
import '../../core/panchang/festivals/archive.dart';
import '../../core/panchang/festivals/engine.dart';
import '../../core/panchang/festivals/logos.dart';
import '../../core/panchang/festivals/photos.dart';
import '../../core/panchang/festivals/emoji.dart';
import '../../core/panchang/festivals/traditions.dart';
import '../../core/theme.dart';
import '../../shared/calendar_nav.dart';
import '../../core/i18n.dart';
import 'panchang_text.dart';

/// Festival icons, chosen by what the day is. Fasting and moon days use a different colour from festivals.
/// One emoji per festival, chosen for what people recognise it by. Festivals that share an image
/// (for example the full moon) share a symbol; the name on the day card tells them apart.
const _festivalEmoji = <String, String>{
  // Hindu festivals, each with the symbol of its deity or observance
  'akshaya_tritiya': '🪙', 'amavasya': '🌑', 'ambedkar_jayanti': '📜', 'bhai_dooj': '👫',
  'bhogi': '🔥', 'chhath': '🌅', 'dattatreya_jayanti': '🕉️', 'deepavali': '🪔',
  'dhanteras': '🏺', 'durga_ashtami': '🌺', 'ekadashi': '🌓', 'ganesh_chaturthi': '🐘',
  'govardhan_puja': '⛰️', 'gudi_padwa': '🚩', 'guru_purnima': '🙏', 'hanuman_jayanti': '🐒',
  'holi': '🎨', 'janmashtami': '🪈', 'kalabhairav_jayanti': '🐕', 'kanuma': '🐄',
  'kartika_purnima': '🕯️', 'karva_chauth': '🌜', 'maha_shivaratri': '🔱', 'masik_shivaratri': '🌘',
  'mahalaya_amavasya': '🍚', 'makar_sankranti': '🪁', 'valentines_day': '💘', 'april_fools': '🃏', 'labour_day': '✊', 'halloween': '🎃', 'nag_panchami': '🐍', 'narasimha_jayanti': '🦁',
  'navaratri': '💃', 'pradosham': '🐂', 'purnima': '🌕', 'raksha_bandhan': '🪢',
  'ram_navami': '🏹', 'ratha_saptami': '🛞', 'sankashti_chaturthi': '🌒', 'tulsi_pujan_diwas': '🪴',
  'ugadi': '🌱', 'vaikuntha_ekadashi': '🌌','vaisakhi': '🌾', 'vasant_panchami': '🦢',
  'vijayadashami': '🗡️',
  // Islamic
  'eid_al_adha': '🐑', 'eid_al_fitr': '🌙', 'islamic_new_year': '🗓️', 'ashura': '🕌',
  'laylat_al_qadr': '✨', 'mawlid': '📿', 'ramadan_start': '🌛',
  // Sikh, Jain, Buddhist
  'guru_nanak_jayanti': '🪯', 'mahavir_jayanti': '🕊️', 'buddha_purnima': '☸️',
  // Christian
  'christmas': '🎄', 'easter': '🐣', 'good_friday': '✝️', 'ash_wednesday': '🌫️',
  'epiphany': '⭐', 'ascension': '☁️', 'pentecost': '🌬️',
  // National and international days
  'republic_day': '🇮🇳', 'independence_day': '🎆', 'gandhi_jayanti': '👓', 'human_rights_day': '⚖️',
  'earth_day': '🌍', 'world_environment_day': '🌳', 'world_water_day': '💧', 'world_wetlands_day': '🦆',
  'world_food_day': '🥗', 'world_health_day': '🩺', 'world_blood_donor_day': '🩸', 'world_aids_day': '🎗️',
  'world_literacy_day': '📖', 'world_population_day': '👥', 'families_day': '👨‍👩‍👧', 'older_persons_day': '🧓',
  'disability_day': '♿', 'peace_day': '☮️', 'un_day': '🇺🇳', 'museum_day': '🏛️', 'yoga_day': '🧘',
  'world_press_freedom_day': '📰',
  'childrens_day': '🎈', 'fathers_day': '👔', 'mens_day': '🧔', 'mothers_day': '💐',
  'womens_day': '💪', 'teachers_day': '🍎', 'new_year': '🎉',
  // Added with the regional and other-faith festivals
  'lohri': '🪵', 'thai_pongal': '🍲', 'bohag_bihu': '🥁', 'rath_yatra': '🛕',
  'paryushan': '🍃', 'navroz': '🌷',
  'karthika_deepam': '🏮', 'bathukamma': '🌼',
  'onam': '🛶', 'varalakshmi_vratam': '🪷',
};

/// The emoji for a festival on the calendar. Falls back to a calendar mark for any festival not listed.
String festivalEmoji(String id) => _festivalEmoji[id] ?? '📅';

/// A festival's logo, drawn in [color] at [size] pixels square.
class FestivalLogo extends StatelessWidget {
  const FestivalLogo({super.key, required this.id, required this.size, required this.color});

  final String id;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // Colour icons (Twemoji) where a festival has one; the outline drawing is the fallback.
    final colourIcon = festivalEmojiAsset[id];
    if (colourIcon != null) {
      return SvgPicture.asset(colourIcon, width: size, height: size);
    }
    return SvgPicture.string(
      festivalLogo(id),
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}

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
      return Icons.temple_buddhist_rounded;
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
    case 'bhogi':
      return Icons.local_fire_department_rounded;
    case 'kanuma':
      return Icons.pets_rounded;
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
    // Other traditions and national days
    case 'mahavir_jayanti':
      return Icons.self_improvement_rounded;
    case 'guru_nanak_jayanti':
      return Icons.menu_book_rounded;
    case 'vaisakhi':
      return Icons.agriculture_rounded;
    case 'new_year':
      return Icons.celebration_rounded;
    case 'world_wetlands_day':
    case 'world_water_day':
      return Icons.water_drop_rounded;
    case 'womens_day':
      return Icons.woman_rounded;
    case 'mens_day':
      return Icons.man_rounded;
    case 'world_press_freedom_day':
      return Icons.newspaper_rounded;
    case 'world_health_day':
      return Icons.health_and_safety_rounded;
    case 'world_blood_donor_day':
      return Icons.local_hospital_rounded;
    case 'earth_day':
    case 'un_day':
      return Icons.public_rounded;
    case 'families_day':
    case 'world_population_day':
      return Icons.groups_rounded;
    case 'museum_day':
      return Icons.museum_rounded;
    case 'world_environment_day':
      return Icons.park_rounded;
    case 'yoga_day':
      return Icons.self_improvement_rounded;
    case 'world_literacy_day':
      return Icons.menu_book_rounded;
    case 'peace_day':
      return Icons.diversity_1_rounded;
    case 'older_persons_day':
      return Icons.elderly_rounded;
    case 'teachers_day':
      return Icons.school_rounded;
    case 'world_food_day':
      return Icons.rice_bowl_rounded;
    case 'childrens_day':
      return Icons.child_friendly_rounded;
    case 'world_aids_day':
      return Icons.volunteer_activism_rounded;
    case 'disability_day':
      return Icons.accessible_rounded;
    case 'human_rights_day':
      return Icons.balance_rounded;
    case 'mothers_day':
      return Icons.favorite_rounded;
    case 'fathers_day':
      return Icons.man_rounded;
    case 'republic_day':
    case 'independence_day':
    case 'ambedkar_jayanti':
    case 'gandhi_jayanti':
      return Icons.flag_rounded;
    case 'epiphany':
    case 'ash_wednesday':
    case 'good_friday':
    case 'easter':
    case 'ascension':
    case 'pentecost':
    case 'christmas':
      return Icons.church_rounded;
    case 'tulsi_pujan_diwas':
      return Icons.local_florist_rounded;
    case 'islamic_new_year':
    case 'ashura':
    case 'mawlid':
      return Icons.mosque_rounded;
    case 'ramadan_start':
    case 'laylat_al_qadr':
    case 'eid_al_fitr':
    case 'eid_al_adha':
      return Icons.nightlight_round_rounded;
    default:
      return Icons.event_rounded;
  }
}

/// Colour that marks a tradition on the grid and in lists. Hindu uses the app's primary colour.
Color traditionColor(String tradition) => switch (tradition) {
  'civil' => const Color(0xFF5C6BC0),
  'international' => const Color(0xFF00897B),
  'christian' => const Color(0xFF1E88E5),
  'islamic' => const Color(0xFF2E7D32),
  'sikh' => const Color(0xFFF9A825),
  'jain' => const Color(0xFFD81B60),
  'buddhist' => const Color(0xFF8D6E63),
  'parsi' => const Color(0xFF6A1B9A),
  _ => const Color(0xFFE65100),
};

/// Fasting and moon days: small markers, and left out of the festival list.
const _tithiOnly = {
  'ekadashi',
  'purnima',
  'amavasya',
  'pradosham',
  'sankashti_chaturthi',
  'masik_shivaratri',
};

/// Weekday name for a date (Sunday first), in the app language.
String _weekdayName(DateTime d) => tr('cal_wd_${d.weekday % 7}');

/// Short month name for month 1 to 12, in the app language.
String _monthShortName(int month) => tr('home_mon_$month');

/// Panchang term as shown on screen. The English term is the lookup id, so it stays in logic.
const _termKeys = <String, String>{
  'Tithi': 'cal_term_tithi',
  'Nakshatra': 'cal_term_nakshatra',
  'Yoga': 'cal_term_yoga',
  'Karana': 'cal_term_karana',
  'Sunrise': 'cal_term_sunrise',
  'Sunset': 'cal_term_sunset',
  'Moonrise': 'cal_term_moonrise',
  'Moonset': 'cal_term_moonset',
  'Brahma': 'cal_term_brahma',
  'Abhijit': 'cal_term_abhijit',
  'Rahu': 'cal_term_rahu',
  'Yamagandam': 'cal_term_yamagandam',
  'Gulika': 'cal_term_gulika',
};

String _termLabel(String term) {
  final key = _termKeys[term];
  return key == null ? term : tr(key);
}

String? _termHelp(String term) {
  switch (term) {
    case 'Tithi':
    case 'Nakshatra':
    case 'Yoga':
    case 'Karana':
    case 'Sunrise':
    case 'Sunset':
    case 'Moonrise':
    case 'Moonset':
    case 'Brahma':
    case 'Abhijit':
      return tr('pan_help_${term.toLowerCase()}');
    case 'Rahu':
    case 'Yamagandam':
    case 'Gulika':
      return tr('pan_help_${term.toLowerCase()}');
  }
  return null;
}

/// Location used until the regional profile (P5) and location choice (P6) exist.
const panchangLocation = PanchangLocation(
  name: 'Hyderabad',
  latDeg: 17.385,
  lonDeg: 78.4867,
  utcOffset: Duration(hours: 5, minutes: 30),
);

const _notesKey = 'panchang_notes';

/// One observance on one civil day, from either the Hindu rules or another tradition.
class _Entry {
  const _Entry({
    required this.id,
    required this.name,
    required this.tradition,
    required this.date,
    required this.tithiOnly,
    required this.approx,
  });

  final String id;
  final String name;
  final String tradition;

  /// UTC midnight of the civil date.
  final DateTime date;

  /// Fasting and moon days: shown as a marker only.
  final bool tithiOnly;

  /// Islamic dates from the tabular calendar can differ by a day or two.
  final bool approx;

  String get label => approx ? trf('cal_approx', {'name': name}) : name;
}

class _DayInfo {
  const _DayInfo(this.panchang, this.hindu);
  final DailyPanchang panchang;
  final HinduDate hindu;
}

/// Hindu calendar and Panchang, with festivals of other traditions and national days (each can be hidden).
/// Month grid with markers, notes per day, and the Panchang for the chosen day.
class PanchangCalendarScreen extends StatefulWidget {
  const PanchangCalendarScreen({super.key});

  @override
  State<PanchangCalendarScreen> createState() => _PanchangCalendarScreenState();
}

class _PanchangCalendarScreenState extends State<PanchangCalendarScreen> {
  /// Festival months computed this session. The device cache keeps them for the next visit, so they load offline.
  static final Map<String, List<FestivalOccurrence>> _memory = {};

  /// Fixed, Easter and Islamic dates per Gregorian year. Cheap, but computed once per year.
  static final Map<int, List<TraditionalDay>> _fixedCache = {};

  late DateTime _month; // UTC, first of the month shown
  late DateTime _selected; // UTC midnight of the chosen civil date
  late Future<List<FestivalOccurrence>> _monthFuture;
  late Future<_DayInfo?> _dayFuture;
  final _noteController = TextEditingController();
  Map<String, String> _notes = {};

  /// Which traditions are shown. All on by default; the choice is kept on the device.
  final Map<String, bool> _show = {for (final t in traditionOrder) t: true};

  @override
  void initState() {
    super.initState();
    _selected = _today();
    _month = DateTime.utc(_selected.year, _selected.month, 1);
    _monthFuture = _loadMonth(_month);
    _dayFuture = _loadDay(_selected);
    _loadNotes();
    _loadShow();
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

  static List<TraditionalDay> _fixedForYear(int year) =>
      _fixedCache.putIfAbsent(year, () => traditionalDaysInYear(year));

  /// One month of festivals. Order: this session's memory, the shipped archive for the year (works offline),
  /// the device cache, then the astronomy. Each step is skipped if its rules fingerprint does not match.
  static Future<List<FestivalOccurrence>> _loadMonth(DateTime m) async {
    final fp = FestivalArchive.rulesFingerprint();
    final key = 'panchang_fest_${m.year}_${m.month}_$fp';
    final mem = _memory[key];
    if (mem != null) return mem;

    try {
      final raw = await rootBundle.loadString(
        FestivalArchive.assetPath(m.year),
      );
      final list = FestivalArchive.monthFromYear(
        raw,
        year: m.year,
        month: m.month,
      );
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
      _notes = {
        for (final i in items) i['date'] as String: i['text'] as String,
      };
      _noteController.text = _notes[_dayKey(_selected)] ?? '';
    });
  }

  Future<void> _loadShow() async {
    final store = await LocalStore.open();
    if (!mounted) return;
    setState(() {
      for (final t in traditionOrder) {
        _show[t] = store.readFlag('panchang_show_$t') ?? true;
      }
      plainCalendarDigits = store.readFlag('panchang_plain_digits') ?? false;
    });
  }

  /// Plain 0-9 numbers on the calendar. Off by default; the choice is kept on the device.
  Future<void> _setPlainDigits(bool value) async {
    setState(() => plainCalendarDigits = value);
    final store = await LocalStore.open();
    await store.writeFlag('panchang_plain_digits', value);
  }

  Future<void> _setShow(String tradition, bool value) async {
    setState(() => _show[tradition] = value);
    final store = await LocalStore.open();
    await store.writeFlag('panchang_show_$tradition', value);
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
        SnackBar(content: Text(text.isEmpty ? tr('cal_note_removed') : tr('cal_note_saved'))),
      );
    }
  }

  /// Saves the note and makes a reminder for it at a chosen time on the selected day. The reminder joins the
  /// Reminders list and sounds as a device alert, the same as every other reminder.
  Future<void> _remindMe() async {
    final text = _noteController.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    if (text.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(tr('pscr_remind_needs_note'))));
      return;
    }
    final picked = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
    if (picked == null || !mounted) return;
    final due = DateTime(_selected.year, _selected.month, _selected.day, picked.hour, picked.minute);
    if (!due.isAfter(DateTime.now())) {
      messenger.showSnackBar(SnackBar(content: Text(tr('pscr_remind_past'))));
      return;
    }
    await _saveNote();
    final now = DateTime.now();
    final firstLine = text.split('\n').first.trim();
    final reminder = Reminder(
      id: now.microsecondsSinceEpoch.toString(),
      title: firstLine.length > 60 ? '${firstLine.substring(0, 60)}…' : firstLine,
      notes: text,
      dueAt: due,
      route: '/tools/calendar',
      createdAt: now,
    );
    if (reminderAlertsSupported) {
      await requestReminderAlertPermission();
    }
    final all = await ReminderStore.load();
    await ReminderStore.save([...all, reminder]);
    await scheduleReminderAlert(reminder);
    if (!mounted) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    messenger.showSnackBar(SnackBar(
      content: Text(trf('pscr_remind_saved', {
        'date': '${numberText(due.day)} ${_monthShortName(due.month)}',
        'time': numberText('$hh:$mm'),
      })),
    ));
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

  /// Everything shown for [_month]: Hindu festivals from the archive, plus other traditions and national days,
  /// filtered by the traditions the user has switched on.
  List<_Entry> _entriesFor(List<FestivalOccurrence> festivals) {
    final all = <_Entry>[
      for (final o in festivals)
        _Entry(
          id: o.rule.id,
          name: festivalNameText(o.rule.id, o.rule.name),
          tradition: o.rule.tradition,
          date: o.civilDate,
          tithiOnly: _tithiOnly.contains(o.rule.id),
          approx: false,
        ),
      for (final t in _fixedForYear(_month.year))
        if (t.date.month == _month.month)
          _Entry(
            id: t.festival.id,
            name: festivalNameText(t.festival.id, t.festival.name),
            tradition: t.festival.tradition,
            date: t.date,
            tithiOnly: false,
            approx: t.festival.approx,
          ),
    ];
    return [
      for (final e in all)
        if (_show[e.tradition] ?? true) e,
    ]..sort((a, b) => a.date.compareTo(b.date));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return CalcPage(
      title: tr('cal_title'),
      maxWidth: 440,
      children: [
        Text(
          tr('cal_location_note'),
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 11),
        ),
        const SizedBox(height: 4),
        MonthYearNav(
          month: _month,
          onPicked: (d) => _select(DateTime.utc(d.year, d.month, d.day)),
          onToday: () => _select(_today()),
        ),
        _filters(context),
        const SizedBox(height: 6),
        FutureBuilder<List<FestivalOccurrence>>(
          future: _monthFuture,
          builder: (context, snap) {
            if (snap.hasError)
              return _error(trf('cal_festivals_failed', {'err': snap.error}));
            final loading = !snap.hasData;
            final entries = _entriesFor(
              snap.data ?? const <FestivalOccurrence>[],
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (loading) const LinearProgressIndicator(minHeight: 2),
                _grid(context, entries),
                _dayCard(context, entries),
                if (!loading) _monthFestivals(context, entries),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _error(String text) => CalcCard(child: Text(text));

  /// Tradition switches. Each chip shows the tradition's colour; tapping hides or shows that tradition.
  Widget _filters(BuildContext context) {
    final c = context.monova;
    // Wraps onto as many lines as needed, so nothing is cut off. Off traditions are dimmed, not struck through.
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final t in traditionOrder)
          _TraditionChip(
            label: traditionText(t, traditionLabels[t] ?? t),
            color: traditionColor(t),
            on: _show[t] ?? true,
            muted: c.muted,
            ink: c.ink,
            border: c.border,
            onTap: () => _setShow(t, !(_show[t] ?? true)),
          ),
        _TraditionChip(
          label: tr('cal_plain_digits'),
          color: c.accentStart,
          on: plainCalendarDigits,
          muted: c.muted,
          ink: c.ink,
          border: c.border,
          onTap: () => _setPlainDigits(!plainCalendarDigits),
        ),
      ],
    );
  }

  Widget _grid(BuildContext context, List<_Entry> entries) {
    final scheme = Theme.of(context).colorScheme;
    final byDay = <int, List<_Entry>>{};
    for (final e in entries) {
      byDay.putIfAbsent(e.date.millisecondsSinceEpoch, () => []).add(e);
    }
    final daysInMonth = DateTime.utc(_month.year, _month.month + 1, 0).day;
    final leading = _month.weekday % 7; // Sunday is the first column
    final today = _today();
    final c = context.monova;
    final cells = <Widget>[
      for (final w in [for (var i = 0; i < 7; i++) tr('pscr_wd_$i')])
        Center(
          child: Text(
            w,
            style: TextStyle(
              color: c.muted,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ),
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
    // Capped and centred, so the dates stay compact on wide screens instead of spreading across them.
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: CalcCard(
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
        ),
      ),
    );
  }

  Color _entryColor(_Entry e, ColorScheme scheme) {
    if (e.tradition == 'hindu')
      return e.tithiOnly ? scheme.tertiary : scheme.primary;
    return traditionColor(e.tradition);
  }

  Widget _dayCell(
    BuildContext context,
    DateTime d,
    List<_Entry> entries, {
    required bool selected,
    required bool isToday,
    required bool hasNote,
    required ColorScheme scheme,
  }) {
    final c = context.monova;
    final fg = selected ? scheme.onPrimary : c.ink;
    // Same lead as the day banner: Makar Sankranti first when it shares a day with another festival.
    final leading = [
      ...entries.where((e) => e.id == 'makar_sankranti'),
      ...entries.where((e) => e.id != 'makar_sankranti'),
    ];
    _Entry? main;
    for (final e in leading) {
      if (!e.tithiOnly) {
        main = e;
        break;
      }
    }
    final shown = main ?? (leading.isNotEmpty ? leading.first : null);
    final moonDay = entries.any((e) => e.id == 'purnima' || e.id == 'amavasya');
    final markerColor = shown == null
        ? Colors.transparent
        : _entryColor(shown, scheme);
    final tip = _tooltip(d, entries, hasNote);
    return Tooltip(
      message: tip,
      waitDuration: const Duration(milliseconds: 300),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        // Taps and hover use the theme colour, not the default grey.
        splashColor: scheme.primary.withValues(alpha: 0.18),
        highlightColor: scheme.primary.withValues(alpha: 0.10),
        hoverColor: scheme.primary.withValues(alpha: 0.08),
        focusColor: scheme.primary.withValues(alpha: 0.12),
        onTap: () => _select(d),
        child: Container(
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: 0.18)
                : moonDay
                    ? scheme.tertiary.withValues(alpha: 0.14)
                    : null,
            borderRadius: BorderRadius.circular(10),
            // Purnima (full moon) and Amavasya (new moon) days get an outline in the accent colour.
            border: moonDay && !selected ? Border.all(color: scheme.tertiary, width: 1.5) : null,
          ),
          child: Stack(
            children: [
              Center(
                // Scales the day down only when a narrow phone cell is shorter than the circle and logo.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // The chosen day is a filled circle; today is a thin ring. Both are the same size, so rows stay even.
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected ? scheme.primary : Colors.transparent,
                        border: isToday && !selected
                            ? Border.all(color: scheme.primary, width: 1.5)
                            : null,
                      ),
                      child: Text(
                        numberText(d.day),
                        style: TextStyle(
                          color: fg,
                          fontWeight: selected || isToday
                              ? FontWeight.w800
                              : FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    // The festival's short name, in its tradition's colour. The full name shows on hover and in the day card.
                    if (shown == null)
                      const SizedBox(height: 12)
                    else
                      // The festival's logo in its tradition's colour. The name shows on hover and in the day card.
                      FestivalLogo(
                        id: shown.id,
                        size: 20,
                        color: selected ? scheme.onPrimary : markerColor,
                      ),
                  ],
                ),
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

  String _tooltip(DateTime d, List<_Entry> entries, bool hasNote) {
    final lines = <String>[
      '${_weekdayName(d)}, ${numberText(d.day)} ${_monthShortName(d.month)}',
    ];
    for (final e in entries) {
      lines.add(e.label);
    }
    // A day with a note shows the note on hover. A day without one invites a note.
    final note = _notes[_dayKey(d)];
    lines.add(
      hasNote && note != null ? trf('cal_tip_note', {'note': note}) : tr('cal_tip_add_note'),
    );
    return lines.join('\n');
  }

  Widget _dayCard(BuildContext context, List<_Entry> entries) {
    final c = context.monova;
    final d = _selected;
    final dayEntries = [
      for (final e in entries)
        if (e.date == d) e,
    ];
    return FutureBuilder<_DayInfo?>(
      future: _dayFuture,
      builder: (context, snap) {
        if (snap.hasError)
          return _error(trf('cal_day_failed', {'err': snap.error}));
        if (!snap.hasData) {
          return CalcCard(
            child: Text(
              tr('cal_calculating'),
              style: TextStyle(color: c.muted),
            ),
          );
        }
        final info = snap.data;
        return CalcCard(
          padding: const EdgeInsets.all(14),
          child: info == null
              ? Text(
                  tr('cal_no_sunrise'),
                  style: TextStyle(color: c.muted),
                )
              : _dayBody(context, info, dayEntries),
        );
      },
    );
  }

  Widget _dayBody(
    BuildContext context,
    _DayInfo info,
    List<_Entry> dayEntries,
  ) {
    final c = context.monova;
    final scheme = Theme.of(context).colorScheme;
    final p = info.panchang;
    final h = info.hindu;
    final d = _selected;
    final tiles = <(String, String)>[
      ('Tithi', trf('cal_ends_at', {'name': tithiPeriodText(h.tithi), 'time': _till(p.tithis)})),
      ('Nakshatra', trf('cal_ends_at', {'name': _first(p.nakshatras, (e) => nakshatraText(e.index, e.name)), 'time': _till(p.nakshatras)})),
      ('Yoga', trf('cal_ends_at', {'name': _first(p.yogas, (e) => yogaText(e.index, e.name)), 'time': _till(p.yogas)})),
      ('Karana', trf('cal_ends_at', {'name': _first(p.karanas, (e) => karanaText(e.name, e.name)), 'time': _till(p.karanas)})),
      ('Sunrise', _hm(p.sunrise, p)),
      ('Sunset', _hm(p.sunset, p)),
      ('Moonrise', p.moonrise == null ? '–' : _hm(p.moonrise!, p)),
      ('Moonset', p.moonset == null ? '–' : _hm(p.moonset!, p)),
    ];
    const muhurtaOrder = [
      'Brahma Muhurtham',
      'Abhijit Muhurtham',
      'Rahu Kalam',
      'Yamagandam',
      'Gulika Kalam',
    ];
    final mainEntries = [
      for (final e in dayEntries)
        e,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Festival banner, or a plain date header on ordinary days.
        if (mainEntries.isNotEmpty) _festivalBanner(context, mainEntries, d),
        Row(
          children: [
            Text(
              numberText(d.day),
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: c.ink,
                height: 1,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${_weekdayName(d)}\n${_monthShortName(d.month)} ${numberText(d.year)}',
                style: TextStyle(color: c.muted, height: 1.2, fontSize: 13),
              ),
            ),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${amantaLabel(h.amantaName)} · ${paksha(h.paksha == 'Shukla')}',
                  style: TextStyle(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          trf('cal_samvat', {'vara': varaLabel(p.vara), 'v': numberText(h.vikramSamvat), 's': numberText(h.shakaSamvat)}),
          style: TextStyle(color: c.muted, fontSize: 11),
        ),
        const SizedBox(height: 8),
        _row(context, tiles.first.$1, tiles.first.$2),
        _twoColumn(context, tiles.sublist(1)),
        const SizedBox(height: 8),
        Text(
          tr('cal_muhurta'),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: c.ink,
            fontSize: 13,
          ),
        ),
        _twoColumn(context, [
          for (final k in muhurtaOrder)
            if (p.muhurtas[k] != null)
              (
                _termLabel(k.replaceAll(' Muhurtham', '').replaceAll(' Kalam', '')),
                '${_hm(p.muhurtas[k]!.start, p)}–${_hm(p.muhurtas[k]!.end, p)}',
              ),
        ]),
        const SizedBox(height: 12),
        _notesEditor(context),
      ],
    );
  }

  /// Festival highlight: the bundled photo with its credit when there is one, otherwise a gradient with the festival icon.
  Widget _festivalBanner(
    BuildContext context,
    List<_Entry> entries,
    DateTime d,
  ) {
    final c = context.monova;
    // Makar Sankranti leads when it shares a day with another festival (for example Thai Pongal),
    // so the kite photo and the name come first.
    final ordered = [
      ...entries.where((e) => e.id == 'makar_sankranti'),
      ...entries.where((e) => e.id != 'makar_sankranti'),
    ];
    final photo = festivalPhotos[ordered.first.id];
    final names = [for (final e in ordered) e.name].join(' · ');
    final subtitle =
        trf('cal_dates_unverified', {'date': '${_weekdayName(d)}, ${numberText(d.day)} ${_monthShortName(d.month)} ${numberText(d.year)}'});
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          names,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        Text(
          subtitle,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
    final box = BorderRadius.circular(16);
    if (photo != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: box,
            child: SizedBox(
              height: 130,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // The whole photo is shown (not cropped), on a dark background for any side spaces.
                  const ColoredBox(color: Color(0xFF0B1F1C)),
                  Image.asset(
                    photo.asset,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Container(
                      decoration: BoxDecoration(gradient: c.aurora),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.75),
                        ],
                      ),
                    ),
                  ),
                  Positioned(left: 12, right: 12, bottom: 10, child: text),
                ],
              ),
            ),
          ),
          // The credit sits under the photo, so it never covers the picture.
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 10),
            child: Text(
              photo.credit,
              style: TextStyle(color: c.muted, fontSize: 10),
            ),
          ),
        ],
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(gradient: c.aurora, borderRadius: box),
      child: Row(
        children: [
          // No photo for this festival: the logo is shown large, on a tile, so the day still has a clear picture.
          Container(
            width: 84,
            height: 84,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(18),
            ),
            child: FestivalLogo(id: ordered.first.id, size: 60, color: Colors.white),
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
        Text(
          tr('cal_note_title'),
          style: TextStyle(fontWeight: FontWeight.w700, color: c.ink),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _noteController,
          maxLines: 3,
          minLines: 1,
          // Room for a long note or a short story. The limit keeps one note within the sync size cap.
          maxLength: 20000,
          decoration: InputDecoration(
            hintMaxLines: 4, hintText: tr('cal_note_hint'),
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 6),
        // Wraps onto a second line on a narrow phone instead of running off the edge.
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 6,
          children: [
            if (saved)
              TextButton(
                onPressed: () {
                  _noteController.clear();
                  _saveNote();
                },
                child: Text(tr('cal_delete_note')),
              ),
            OutlinedButton.icon(
              onPressed: _remindMe,
              icon: const Icon(Icons.alarm_add_rounded, size: 18),
              label: Text(tr('pscr_remind_me')),
            ),
            FilledButton(onPressed: _saveNote, child: Text(tr('cal_save_note'))),
          ],
        ),
      ],
    );
  }

  Widget _monthFestivals(BuildContext context, List<_Entry> entries) {
    final c = context.monova;
    final scheme = Theme.of(context).colorScheme;
    // Only festivals here. Fasting and moon days are already marked on the grid, so they stay out of this list.
    final inMonth = [
      for (final e in entries)
        if (!e.tithiOnly) e,
    ];
    if (inMonth.isEmpty) return const SizedBox.shrink();
    return CalcCard(
      title: trf('cal_festivals_in', {'month': monthLongNames[_month.month - 1]}),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
      child: Column(
        children: [
          for (final e in inMonth)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _select(e.date),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    SizedBox(
                      width: 26,
                      child: Center(
                        child: FestivalLogo(id: e.id, size: 24, color: _entryColor(e, scheme)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        e.label,
                        style: TextStyle(
                          color: c.ink,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Text(
                      '${numberText(e.date.day)} ${_monthShortName(e.date.month)}',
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

  /// A label with a hover explanation, for terms people may not know (tithi, nakshatra, muhurta).
  Widget _label(
    BuildContext context,
    String label, {
    required TextStyle style,
  }) {
    final help = _termHelp(label);
    final text = Text(_termLabel(label), style: style);
    if (help == null) return text;
    return Tooltip(
      message: help,
      waitDuration: const Duration(milliseconds: 250),
      child: MouseRegion(cursor: SystemMouseCursors.help, child: text),
    );
  }

  /// Label and value pairs in two columns, without boxes, so the day card stays short.
  Widget _twoColumn(BuildContext context, List<(String, String)> items) {
    final c = context.monova;
    final half = (items.length + 1) ~/ 2;
    Widget cell(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(
            context,
            label,
            style: TextStyle(color: c.muted, fontSize: 11),
          ),
          // Values wrap rather than being cut off, so the whole time and name always show.
          Text(
            value,
            style: TextStyle(
              color: c.ink,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            children: [for (final i in items.take(half)) cell(i.$1, i.$2)],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            children: [for (final i in items.skip(half)) cell(i.$1, i.$2)],
          ),
        ),
      ],
    );
  }

  /// One line of the Panchang: label on the left, value on the right, with a hairline between rows.
  Widget _row(BuildContext context, String label, String value) {
    final c = context.monova;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.border, width: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _label(
              context,
              label,
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: c.ink,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _first(List<ElementPeriod> l, String Function(ElementPeriod) label) => l.isEmpty ? '–' : label(l.first);

  static String _till(List<ElementPeriod> l) {
    if (l.isEmpty) return '–';
    final t = l.first.end.add(panchangLocation.utcOffset);
    return '${numberText(t.hour.toString().padLeft(2, '0'))}:${numberText(t.minute.toString().padLeft(2, '0'))}';
  }

  static String _hm(DateTime utc, DailyPanchang p) {
    final t = utc.add(p.location.utcOffset);
    return '${numberText(t.hour.toString().padLeft(2, '0'))}:${numberText(t.minute.toString().padLeft(2, '0'))}';
  }
}

/// A tradition switch. Hovering it lights it up in the tradition's colour; tapping hides or shows that tradition.
class _TraditionChip extends StatefulWidget {
  const _TraditionChip({
    required this.label,
    required this.color,
    required this.on,
    required this.muted,
    required this.ink,
    required this.border,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool on;
  final Color muted;
  final Color ink;
  final Color border;
  final VoidCallback onTap;

  @override
  State<_TraditionChip> createState() => _TraditionChipState();
}

class _TraditionChipState extends State<_TraditionChip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final lit = _hover;
    final fill = lit
        ? widget.color.withValues(alpha: widget.on ? 0.18 : 0.08)
        : Colors.transparent;
    final edge = lit || widget.on
        ? widget.color.withValues(alpha: lit ? 0.9 : 0.5)
        : widget.border;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: edge, width: lit ? 1.2 : 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: widget.on
                      ? widget.color
                      : widget.muted.withValues(alpha: 0.35),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(child: Text(
                widget.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: widget.on
                      ? widget.ink
                      : widget.muted.withValues(alpha: 0.6),
                ),
              )),
            ],
          ),
        ),
      ),
    );
  }
}
