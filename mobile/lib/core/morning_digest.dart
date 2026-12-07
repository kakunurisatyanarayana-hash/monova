import 'package:flutter/services.dart';

import 'i18n.dart';
import 'local_store.dart';
import 'notify.dart';
import 'panchang/festivals/archive.dart';
import 'panchang/festivals/traditions.dart';
import 'profile_store.dart';
import 'reminders.dart';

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
    return;
  }
  final name = (await loadProfile())?.name.trim() ?? '';
  final reminders = await ReminderStore.load();
  final festivals = _FestivalsByDay();
  for (var d = 0; d < _digestDays; d++) {
    final day = DateTime(today.year, today.month, today.day + d);
    final when = DateTime(day.year, day.month, day.day, digestHour, digestMinute);
    final due = [
      for (final r in reminders)
        if (!r.done && _sameDay(r.dueAt, day)) r.title,
    ];
    final festival = await festivals.nameOn(day);
    await scheduleDailyAlert(
      id: _digestIdBase + d,
      title: digestTitle(name: name, festival: festival),
      body: digestBody(due),
      when: when,
    );
  }
}

/// The heading: a festival wish when a festival falls on the day, otherwise a greeting with the name.
String digestTitle({required String name, String? festival}) {
  if (festival != null) return trf('dg_wish_festival', {'festival': festival});
  return name.isEmpty ? tr('dg_greet_morning') : trf('dg_greet_named', {'name': name});
}

/// The line under the heading: what is due that day, or a note that nothing is.
String digestBody(List<String> due) {
  if (due.isEmpty) return tr('dg_none');
  final shown = due.take(3).join(', ');
  final more = due.length - 3;
  final list = trf('dg_due_today', {'items': shown});
  return more > 0 ? '$list · ${trf('dg_more', {'n': more})}' : list;
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Looks up festivals day by day from the shipped archive for the year and month, and the fixed-date festivals.
/// Each year file is read once per refresh.
class _FestivalsByDay {
  final _years = <String, String?>{};
  final _fixed = <int, List<TraditionalDay>>{};

  Future<String?> nameOn(DateTime day) async {
    final fixed = _fixed.putIfAbsent(day.year, () => traditionalDaysInYear(day.year));
    for (final t in fixed) {
      if (t.date.year == day.year && t.date.month == day.month && t.date.day == day.day) {
        return _localName('fest_name_${t.festival.id}', t.festival.name);
      }
    }
    final raw = await _yearFile(day.year);
    if (raw == null) return null;
    final list = FestivalArchive.monthFromYear(raw, year: day.year, month: day.month);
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
