// Time arithmetic for the time calculator. Pure Dart, no network.
// Times are minutes since midnight (0 to 1439). Time zones are fixed offsets from UTC, so daylight saving is not applied.

const minutesPerDay = 1440;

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
  if (days == 0) return 'Same day';
  if (days == 1) return 'Next day';
  if (days == -1) return 'Previous day';
  return days > 0 ? '+$days days' : '$days days';
}

/// A time zone the converter knows, with its fixed offset from UTC in minutes.
class TimeZoneOption {
  const TimeZoneOption(this.name, this.offsetMinutes);

  final String name;
  final int offsetMinutes;

  /// "UTC+05:30" style label.
  String get offsetLabel {
    final sign = offsetMinutes < 0 ? '-' : '+';
    final abs = offsetMinutes.abs();
    return 'UTC$sign${(abs ~/ 60).toString().padLeft(2, '0')}:${(abs % 60).toString().padLeft(2, '0')}';
  }
}

const timeZones = [
  TimeZoneOption('India (IST)', 330),
  TimeZoneOption('UTC', 0),
  TimeZoneOption('United Arab Emirates (GST)', 240),
  TimeZoneOption('Saudi Arabia (AST)', 180),
  TimeZoneOption('Singapore (SGT)', 480),
  TimeZoneOption('Malaysia (MYT)', 480),
  TimeZoneOption('Thailand (ICT)', 420),
  TimeZoneOption('China (CST)', 480),
  TimeZoneOption('Japan (JST)', 540),
  TimeZoneOption('Central Europe (CET)', 60),
  TimeZoneOption('South Africa (SAST)', 120),
  TimeZoneOption('New York (EST)', -300),
  TimeZoneOption('Chicago (CST)', -360),
  TimeZoneOption('Los Angeles (PST)', -480),
  TimeZoneOption('Sydney (AEST)', 600),
];

/// The clock time in [to] when it is [minutes] in [from], and how many days it moved.
({int minutes, int days}) convertZone(int minutes, TimeZoneOption from, TimeZoneOption to) {
  return shiftTime(minutes, to.offsetMinutes - from.offsetMinutes);
}
