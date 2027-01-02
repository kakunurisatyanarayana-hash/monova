import 'dart:convert';
import 'record_book.dart';

import 'reminder_feed.dart';
import 'format.dart';
import 'loans.dart';
import 'local_store.dart';
import 'notify.dart';
import 'property_store.dart';
import 'reminders.dart';
import 'rent_status.dart';

/// Ids of rent alerts start with this, so they can be told apart from reminders the user set by hand.
const rentAlertPrefix = 'auto-rent-';

/// Ids of the phone alerts this module scheduled last time, so stale ones can be cancelled.
const _scheduledAlertsKey = 'monova.alerts.scheduled';

/// Rent alerts fire at 9 in the morning on the due day. Rent due later today fires about a minute from now.
const _alertHour = 9;

/// How many days ahead rent is alerted. Matches the Home card's "due soon" window.
const rentAlertWindowDays = 3;

String _dayKey(DateTime d) =>
    '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

DateTime _alertTime(DateTime due, DateTime now) {
  final nine = DateTime(due.year, due.month, due.day, _alertHour);
  if (nine.isAfter(now)) return nine;
  return now.add(const Duration(minutes: 1));
}

/// Every phone alert that should exist right now, built from saved rent and loan dates.
/// Pure: it reads no storage and schedules nothing, so it can be tested directly.
/// Rent that is already overdue gets no alert; the Home card keeps showing it.
List<Reminder> autoAlertsFor(
  PropertyBook book,
  List<Loan> loans,
  DateTime now,
) {
  final alerts = <Reminder>[];
  for (final row in rentDueRows(book, now, windowDays: rentAlertWindowDays)) {
    if (row.kind == RentDueKind.overdue) continue;
    final due = row.status.dueOn;
    final amount = money(row.status.owedCents / 100);
    alerts.add(
      Reminder(
        id: '$rentAlertPrefix${row.tenancy.id}-${_dayKey(due)}',
        title: 'Rent due ${dayShort(due)}: ${row.tenancy.name}',
        notes: '$amount due',
        dueAt: _alertTime(due, now),
        createdAt: now,
        route: '/rent-due',
      ),
    );
  }
  for (final loan in loans) {
    if (LoanStore.loanReminderFor(loan, now: now) case final r?) alerts.add(r);
  }
  return alerts;
}

/// Brings the phone's alerts in line with the saved rent and loan dates. Safe to call often:
/// each alert is replaced by id, and alerts for paid or changed dates are cancelled.
/// Does nothing where phone notifications are not available (web).
Future<void> syncAutoAlerts({DateTime? now}) async {
  if (!reminderAlertsSupported) return;
  final t = now ?? DateTime.now();
  for (final book in RecordBook.values) {
    await book.run(() => _refreshBookAlerts(t));
  }
}

Future<void> _refreshBookAlerts(DateTime t) async {
  final scheduledKey = RecordBook.current.key(_scheduledAlertsKey);
  try {
    final feed = await loadReminderFeed(now: t);
    // Past dates stay visible in-app; do not repeatedly notify after each save.
    final alerts = feed.all
        .where((r) => !r.done && r.dueAt.isAfter(t))
        .toList();
    if (alerts.isNotEmpty) await requestReminderAlertPermission();
    for (final r in alerts) {
      await scheduleReminderAlert(r);
    }
    // Also clear legacy generated reminders that were scheduled before the unified feed.
    final wantedIds = {for (final r in alerts) r.id};
    for (final old in await ReminderStore.load()) {
      if (isRecordReminder(old) && !wantedIds.contains(old.id)) {
        await cancelReminderAlert(old);
      }
    }
    final store = await LocalStore.open();
    final wanted = {for (final r in alerts) r.id};
    final previous = [
      for (final m in store.readList(scheduledKey)) m['id'] as String,
    ];
    for (final id in previous) {
      if (!wanted.contains(id)) await cancelReminderAlertById(id);
    }
    await store.writeText(
      scheduledKey,
      jsonEncode([
        for (final id in wanted) {'id': id},
      ]),
    );
  } catch (_) {
    // Alerts are a convenience. A damaged record or a plugin error must not break the app.
  }
}
