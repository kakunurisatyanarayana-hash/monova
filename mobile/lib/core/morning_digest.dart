import 'package:flutter/services.dart';

import '../features/tools/panchang_text.dart';
import 'birthdays.dart';
import 'entry_store.dart';
import 'i18n.dart';
import 'local_store.dart';
import 'notify.dart';
import 'panchang/daily.dart';
import 'panchang/festivals/archive.dart';
import 'panchang/festivals/traditions.dart';
import 'profile_store.dart';
import 'reminder_feed.dart';

/// Where the day's tithi is worked out. Same place as the calendar.
const _place = PanchangLocation(
  name: 'Hyderabad',
  latDeg: 17.385,
  lonDeg: 78.4867,
  utcOffset: Duration(hours: 5, minutes: 30),
);

/// Saved setting: whether the morning digest is shown. On when the setting has never been changed.
const digestFlagKey = 'digest_on';

/// When the digest arrives, in Indian time.
const digestHour = 7;
const digestMinute = 30;

/// Days ahead that get a digest. Each refresh replaces them, so the text stays current.
const _digestDays = 7;

/// Alert ids for the digests, kept apart from the reminder ids.
const _digestIdBase = 880000;

/// Schedules a short morning message for each of the next few days. Each one has the greeting, the festival
/// on that day (if any), and the reminders and dues for that day. Safe to call often: it replaces the old ones.
Future<void> refreshMorningDigest({DateTime? now}) async {
  final today = now ?? DateTime.now();
  final store = await LocalStore.open();
  final on = store.readFlag(digestFlagKey) ?? true;
  if (!on) {
    for (var d = 0; d < _digestDays; d++) {
      await cancelDailyAlert(_digestIdBase + d);
    }
  } else {
    final name = (await loadProfile())?.name.trim() ?? '';
    final reminders = (await loadReminderFeed(now: today)).all;
    final birthdays = await loadBirthdays();
    final festivals = _FestivalsByDay();
    for (var d = 0; d < _digestDays; d++) {
      final day = DateTime(today.year, today.month, today.day + d);
      final when = DateTime(
        day.year,
        day.month,
        day.day,
        digestHour,
        digestMinute,
      );
      final birthdayNames = [
        for (final b in birthdays)
          if (b.isOn(day)) b.name,
      ];
      final due = [
        for (final n in birthdayNames) trf('dg_birthday', {'name': n}),
        for (final r in reminders)
          if (!r.done &&
              r.dueAt.isBefore(DateTime(day.year, day.month, day.day + 1)))
            r.title,
      ];
      final festival = await festivals.nameOn(day);
      final panchang = PanchangCalculator.forDate(day, _place);
      final tithi = panchang == null
          ? null
          : tithiPeriodText(panchang.tithiAtSunrise.index);
      await scheduleDailyAlert(
        id: _digestIdBase + d,
        title: digestTitle(
          name: name,
          festival: festival,
          birthday: birthdayNames.isEmpty ? null : birthdayNames.first,
        ),
        body: digestBody(due, tithi: tithi),
        when: when,
      );
    }
  }
  await refreshEveningLog(today: today);
}

/// The heading: a festival wish when a festival falls on the day, otherwise a greeting with the name.
String digestTitle({required String name, String? festival, String? birthday}) {
  if (festival != null) return trf('dg_wish_festival', {'festival': festival});
  if (birthday != null) return trf('dg_wish_birthday', {'name': birthday});
  return name.isEmpty
      ? tr('dg_greet_morning')
      : trf('dg_greet_named', {'name': name});
}

/// The line under the heading: the day's tithi, then what is due that day (or a note that nothing is).
String digestBody(List<String> due, {String? tithi}) {
  final dues = due.isEmpty
      ? tr('dg_none')
      : () {
          final shown = due.take(3).join(', ');
          final more = due.length - 3;
          final list = trf('dg_due_today', {'items': shown});
          return more > 0 ? '$list · ${trf('dg_more', {'n': more})}' : list;
        }();
  return tithi == null ? dues : '${trf('dg_tithi', {'tithi': tithi})} · $dues';
}

/// Alert ids for the evening "log today" reminders, kept apart from the digests.
const _eveningIdBase = 890000;
const eveningFlagKey = 'evening_log_on';
const eveningHour = 21;

/// Schedules an evening nudge to record the day's spending and income. Tonight's nudge is skipped if an entry
/// for today is already saved. Replaces the old nudges each time it runs.
Future<void> refreshEveningLog({required DateTime today}) async {
  final store = await LocalStore.open();
  final on = store.readFlag(eveningFlagKey) ?? true;
  if (!on) {
    for (var d = 0; d < _digestDays; d++) {
      await cancelDailyAlert(_eveningIdBase + d);
    }
    return;
  }
  final entries = await EntryStore.loadEntries();
  final loggedToday = entries.any((e) => _sameDay(e.date, today));
  for (var d = 0; d < _digestDays; d++) {
    final day = DateTime(today.year, today.month, today.day + d);
    final when = DateTime(day.year, day.month, day.day, eveningHour, 0);
    if (d == 0 && loggedToday) {
      await cancelDailyAlert(_eveningIdBase + d);
      continue;
    }
    await scheduleDailyAlert(
      id: _eveningIdBase + d,
      title: tr('dg_log_title'),
      body: tr('dg_log_body'),
      when: when,
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Looks up festivals day by day from the shipped archive for the year and month, and the fixed-date festivals.
/// Each year file is read once per refresh.
class _FestivalsByDay {
  final _years = <String, String?>{};
  final _fixed = <int, List<TraditionalDay>>{};

  Future<String?> nameOn(DateTime day) async {
    final fixed = _fixed.putIfAbsent(
      day.year,
      () => traditionalDaysInYear(day.year),
    );
    for (final t in fixed) {
      if (t.date.year == day.year &&
          t.date.month == day.month &&
          t.date.day == day.day) {
        return _localName('fest_name_${t.festival.id}', t.festival.name);
      }
    }
    final raw = await _yearFile(day.year);
    if (raw == null) return null;
    final list = FestivalArchive.monthFromYear(
      raw,
      year: day.year,
      month: day.month,
    );
    if (list == null) return null;
    for (final o in list) {
      final c = o.civilDate;
      if (c.year == day.year && c.month == day.month && c.day == day.day) {
        return _localName('fest_name_${o.rule.id}', o.rule.name);
      }
    }
    return null;
  }

  Future<String?> _yearFile(int year) async {
    final key = '$year';
    if (_years.containsKey(key)) return _years[key];
    try {
      // The archive file holds the whole year; read it once per refresh.
      final raw = await rootBundle.loadString(FestivalArchive.assetPath(year));
      _years[key] = raw;
    } catch (_) {
      _years[key] = null;
    }
    return _years[key];
  }
}

String _localName(String key, String fallback) {
  final text = tr(key);
  return text == key ? fallback : text;
}
