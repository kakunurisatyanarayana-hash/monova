import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminders.dart';
import 'record_book.dart';

const _channelId = 'monova_reminders';
const _channelName = 'Reminders';
const _channelDescription = 'Bills, warranties, rent and other reminders you set in MONOVA';

/// This app is used in India, so reminder times are read in Indian time.
const _zone = 'Asia/Kolkata';

final _plugin = FlutterLocalNotificationsPlugin();
bool _ready = false;

Future<void> initReminderAlerts() async {
  if (_ready) return;
  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation(_zone));
  const android = AndroidInitializationSettings('@mipmap/ic_launcher');
  await _plugin.initialize(settings: const InitializationSettings(android: android));
  _ready = true;
}

bool get reminderAlertsSupported => true;

/// Asks Android for permission to post notifications (Android 13 and newer). Returns whether it was granted.
Future<bool> requestReminderAlertPermission() async {
  await initReminderAlerts();
  final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  return (await android?.requestNotificationsPermission()) ?? false;
}

int _notificationId(String reminderId) => reminderNotificationId(RecordBook.current.key(reminderId));

Future<void> cancelReminderAlert(Reminder r) => cancelReminderAlertById(r.id);

/// Cancels the alert with this reminder id, whether or not the reminder is still saved.
Future<void> cancelReminderAlertById(String id) async {
  await initReminderAlerts();
  await _plugin.cancel(id: _notificationId(id));
  // Clean up alerts scheduled by older builds while moving to stable IDs.
  if (RecordBook.current != RecordBook.original) return;
  final legacyId = id.hashCode & 0x7fffffff;
  if (legacyId != _notificationId(id)) await _plugin.cancel(id: legacyId);

}

/// Whether Android allows exact alarms for this app (Android 12 and newer need the user to grant it).
Future<bool> canScheduleExactReminders() async {
  await initReminderAlerts();
  final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  return (await android?.canScheduleExactNotifications()) ?? false;
}

/// Opens the system screen where the user can allow exact alarms for MONOVA. Returns whether it is allowed now.
Future<bool> requestExactReminderPermission() async {
  await initReminderAlerts();
  final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  return (await android?.requestExactAlarmsPermission()) ?? false;
}

/// Schedules the reminder for its due time. Safe to call again after any change: the old alert is replaced.
/// Uses exact alarms when the user has allowed them, so the reminder fires on time even in battery-saving mode.
/// Falls back to inexact alarms (may arrive late) when exact alarms are not allowed.
Future<void> scheduleReminderAlert(Reminder r) async {
  await initReminderAlerts();
  await cancelReminderAlert(r);
  if (r.done || !r.dueAt.isAfter(DateTime.now())) return;
  final exact = await canScheduleExactReminders();
  await _plugin.zonedSchedule(
    id: _notificationId(r.id),
    title: r.title,
    body: r.notes.isEmpty ? 'Reminder from MONOVA' : r.notes,
    scheduledDate: tz.TZDateTime.from(r.dueAt, tz.local),
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
    ),
    androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
  );
}

const _digestChannelId = 'monova_digest';
const _digestChannelName = 'Morning digest';
const _digestChannelDescription = 'A short morning message with the day\'s greeting, festival and dues';

/// Schedules one morning digest at [when] under a fixed [id]. Replaces any earlier digest with that id.
Future<void> scheduleDailyAlert({required int id, required String title, required String body, required DateTime when}) async {
  await initReminderAlerts();
  await _plugin.cancel(id: id);
  if (!when.isAfter(DateTime.now())) return;
  await _plugin.zonedSchedule(
    id: id,
    title: title,
    body: body,
    scheduledDate: tz.TZDateTime.from(when, tz.local),
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails(
        _digestChannelId,
        _digestChannelName,
        channelDescription: _digestChannelDescription,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    ),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
  );
}

/// Removes a digest that was scheduled under [id].
Future<void> cancelDailyAlert(int id) async {
  await initReminderAlerts();
  await _plugin.cancel(id: id);
}
