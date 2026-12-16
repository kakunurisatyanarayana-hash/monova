// Spoken answers that do not need the user's data: the time in a city, and the festivals of a month.
// Pure apart from the bundled time zone database. Festival dates come from the Panchang engine, which is not yet
// checked against a printed almanac, so the answer always says the dates are approximate.

import 'package:timezone/timezone.dart' as tz;

import '../panchang/daily.dart';
import '../panchang/festivals/engine.dart';
import '../panchang/festivals/rules.dart';
import '../time_calc.dart';

/// Names people say that are not a zone's city name, mapped to a zone. Telugu and Hindi spellings are included.
const _zoneAliases = <String, String>{
  'india': 'Asia/Kolkata', 'bharat': 'Asia/Kolkata', 'hyderabad': 'Asia/Kolkata', 'telangana': 'Asia/Kolkata',
  'andhra': 'Asia/Kolkata', 'delhi': 'Asia/Kolkata', 'mumbai': 'Asia/Kolkata', 'chennai': 'Asia/Kolkata',
  'bangalore': 'Asia/Kolkata', 'bengaluru': 'Asia/Kolkata',
  'usa': 'America/New_York', 'america': 'America/New_York', 'united states': 'America/New_York',
  'uk': 'Europe/London', 'england': 'Europe/London', 'britain': 'Europe/London',
  'uae': 'Asia/Dubai',
  'భారత్': 'Asia/Kolkata', 'ఇండియా': 'Asia/Kolkata', 'హైదరాబాద్': 'Asia/Kolkata', 'అమెరికా': 'America/New_York',
  'న్యూయార్క్': 'America/New_York', 'లండన్': 'Europe/London', 'దుబాయ్': 'Asia/Dubai', 'టోక్యో': 'Asia/Tokyo',
  'సింగపూర్': 'Asia/Singapore',
  'भारत': 'Asia/Kolkata', 'हिंदुस्तान': 'Asia/Kolkata', 'हैदराबाद': 'Asia/Kolkata', 'दिल्ली': 'Asia/Kolkata',
  'मुंबई': 'Asia/Kolkata', 'अमेरिका': 'America/New_York', 'न्यूयॉर्क': 'America/New_York', 'लंदन': 'Europe/London',
  'दुबई': 'Asia/Dubai', 'टोक्यो': 'Asia/Tokyo', 'सिंगापुर': 'Asia/Singapore',
};

/// "new york" becomes "New York"; Telugu and Hindi names are shown as they are written.
String _displayName(String name) => RegExp(r'^[a-z ]+$').hasMatch(name)
    ? name.split(' ').map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' ')
    : name;

/// Whether [text] mentions [name] as a word. Latin names must not sit inside a longer word.
bool _mentions(String lower, String name) {
  if (RegExp(r'^[a-z ]+$').hasMatch(name)) {
    return RegExp('(^|[^a-z])${RegExp.escape(name)}(\$|[^a-z])').hasMatch(lower);
  }
  return lower.contains(name);
}

/// The time zone of the city or country said in [text], or null when none is recognised. Returns the zone name and
/// the name to show ("New York", "India").
({String zone, String label})? cityZoneFor(String text) {
  final lower = text.toLowerCase();
  // Longest names first, so "new york" wins over "york".
  final aliases = _zoneAliases.entries.toList()..sort((a, b) => b.key.length.compareTo(a.key.length));
  for (final e in aliases) {
    if (_mentions(lower, e.key)) return (zone: e.value, label: _displayName(e.key));
  }
  final zones = [
    for (final name in timeZoneNames())
      if (name.contains('/') && !name.startsWith('Etc/') && !name.startsWith('SystemV/'))
        (zone: name, city: name.split('/').last.replaceAll('_', ' ').toLowerCase()),
  ]..sort((a, b) => b.city.length.compareTo(a.city.length));
  for (final z in zones) {
    if (_mentions(lower, z.city)) return (zone: z.zone, label: zoneLabel(z.zone).split(' (').first);
  }
  return null;
}

const _shortMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _shortDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// The current time in [zone], for example "New York: 04:30, Wed 16 Dec, UTC-05:00". [nowUtc] is the instant asked
/// about; tests pass a fixed one.
String worldTimeAnswer({required String zone, required String label, required DateTime nowUtc, bool telugu = false}) {
  initTimeZones();
  final at = tz.TZDateTime.from(nowUtc, tz.getLocation(zone));
  final clock = clockText(at.hour * 60 + at.minute);
  final offset = offsetLabelFor(zone, at);
  if (telugu) return '$label లో ఇప్పుడు $clock ($offset).';
  final day = _shortDays[at.weekday - 1];
  return 'Current time in $label: $clock, $day ${at.day} ${_shortMonths[at.month - 1]}, $offset.';
}

const _hyderabad = PanchangLocation(
  name: 'Hyderabad',
  latDeg: 17.385,
  lonDeg: 78.4867,
  utcOffset: Duration(hours: 5, minutes: 30),
);

/// Festival occurrences whose date falls from [from] to [to] (both inclusive, date only), in Hyderabad.
/// Computes each year it needs, so the first call for a year takes a moment.
List<FestivalOccurrence> festivalsBetween(DateTime from, DateTime to) {
  final start = DateTime(from.year, from.month, from.day);
  final end = DateTime(to.year, to.month, to.day);
  final out = <FestivalOccurrence>[];
  for (var year = start.year; year <= end.year; year++) {
    for (final o in FestivalEngine.forYear(year: year, location: _hyderabad)) {
      final d = DateTime(o.civilDate.year, o.civilDate.month, o.civilDate.day);
      if (d.isBefore(start) || d.isAfter(end)) continue;
      out.add(o);
    }
  }
  out.sort((a, b) => a.civilDate.compareTo(b.civilDate));
  return out;
}

/// The festivals of this month from [today], or of the next 60 days. Says the dates are approximate.
String festivalAnswer({
  required DateTime today,
  required bool monthOnly,
  bool telugu = false,
  List<FestivalOccurrence>? occurrences,
}) {
  final end = monthOnly
      ? DateTime(today.year, today.month + 1, 0)
      : today.add(const Duration(days: 60));
  // [occurrences] lets tests pass a fixed list; the app computes the festivals from the calendar rules.
  final list = occurrences ?? festivalsBetween(today, end);
  final scope = monthOnly
      ? (telugu ? 'ఈ నెల' : 'This month')
      : (telugu ? 'రాబోయే 60 రోజుల్లో' : 'In the next 60 days');
  final note = telugu
      ? 'తేదీలు సుమారు (±1 రోజు), ఇంకా ముద్రిత పంచాంగంతో సరిచూడలేదు. స్థానం: హైదరాబాద్.'
      : 'Dates are approximate (within a day) and not yet checked against a printed almanac. Place: Hyderabad.';
  if (list.isEmpty) {
    return telugu ? '$scope పండుగలు లేవు.\n$note' : '$scope: no festivals found.\n$note';
  }
  final lines = [
    for (final o in list)
      '${o.civilDate.day} ${_shortMonths[o.civilDate.month - 1]}: ${o.rule.name}',
  ];
  return '${telugu ? 'పండుగలు' : 'Festivals'} — $scope:\n${lines.join('\n')}\n$note';
}
