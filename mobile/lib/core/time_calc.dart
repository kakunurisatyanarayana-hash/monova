// Time arithmetic for the time calculator. Pure Dart apart from the time zone database, which is bundled in the app
// (package timezone), so it works offline and applies daylight saving where the zone has it.
// Times are minutes since midnight (0 to 1439).

import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'i18n.dart';

const minutesPerDay = 1440;

bool _zonesReady = false;

/// Loads the bundled time zone database once. Safe to call again.
void initTimeZones() {
  if (_zonesReady) return;
  tzdata.initializeTimeZones();
  _zonesReady = true;
}

/// Minutes from [start] to [end], going forward past midnight when [end] is earlier. The same time gives 0.
int minutesBetween(int start, int end) => ((end - start) % minutesPerDay + minutesPerDay) % minutesPerDay;

/// [start] moved by [delta] minutes (negative goes back), wrapped to one day. [days] is how many days it crossed.
({int minutes, int days}) shiftTime(int start, int delta) {
  final total = start + delta;
  final days = (total / minutesPerDay).floor();
  return (minutes: total - days * minutesPerDay, days: days);
}

/// "2 h 05 min", "45 min", "0 min".
String formatMinutes(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m min';
  return '$h h ${m.toString().padLeft(2, '0')} min';
}

/// A clock time in 24-hour form, for example "09:05".
String clockText(int minutes) {
  final m = ((minutes % minutesPerDay) + minutesPerDay) % minutesPerDay;
  return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
}

/// What a day shift means in words: "Same day", "Next day", "Previous day", or "+2 days" and so on.
String dayShiftText(int days) {
  if (days == 0) return tr('cfin_time_same_day');
  if (days == 1) return tr('cfin_time_next_day');
  if (days == -1) return tr('cfin_time_prev_day');
  return days > 0 ? trf('cfin_time_days_ahead', {'n': days}) : trf('cfin_time_days_back', {'n': days});
}

/// Every time zone name in the bundled database, sorted, for example "Asia/Kolkata".
List<String> timeZoneNames() {
  initTimeZones();
  final names = tz.timeZoneDatabase.locations.keys.toList()..sort();
  return names;
}

/// A readable name: "Asia/Kolkata" becomes "Kolkata (Asia)".
String zoneLabel(String name) {
  final parts = name.split('/');
  if (parts.length == 1) return name.replaceAll('_', ' ');
  final city = parts.sublist(1).join(' / ').replaceAll('_', ' ');
  return '$city (${parts.first})';
}

/// The offset of [zone] from UTC on [day], as "UTC+05:30". Uses daylight saving when the zone has it that day.
String offsetLabelFor(String zone, DateTime day) {
  initTimeZones();
  final loc = tz.getLocation(zone);
  final at = tz.TZDateTime(loc, day.year, day.month, day.day, 12);
  final minutes = at.timeZoneOffset.inMinutes;
  final sign = minutes < 0 ? '-' : '+';
  final abs = minutes.abs();
  return 'UTC$sign${(abs ~/ 60).toString().padLeft(2, '0')}:${(abs % 60).toString().padLeft(2, '0')}';
}

/// The clock time in [toZone] when it is [minutes] on [day] in [fromZone], and how many days it moved.
/// Daylight saving is applied for that day in both zones.
({int minutes, int days}) convertZone(int minutes, String fromZone, String toZone, DateTime day) {
  initTimeZones();
  final from = tz.getLocation(fromZone);
  final to = tz.getLocation(toZone);
  final src = tz.TZDateTime(from, day.year, day.month, day.day, minutes ~/ 60, minutes % 60);
  final dst = tz.TZDateTime.from(src, to);
  final srcDay = DateTime(src.year, src.month, src.day);
  final dstDay = DateTime(dst.year, dst.month, dst.day);
  return (minutes: dst.hour * 60 + dst.minute, days: dstDay.difference(srcDay).inDays);
}
