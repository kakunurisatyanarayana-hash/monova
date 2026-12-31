/// Scheduling policy is independent of Flutter and the destination APIs.
class BackupSchedule {
  const BackupSchedule({
    this.enabled = false,
    this.days = 1,
    this.localFolder = '',
    this.drive = false,
    this.localAt,
    this.driveAt,
    this.localError = '',
    this.driveError = '',
    this.revision = '',
    this.mode = 'interval',
    this.hours = 6,
    this.atHour = 21,
    this.atMinute = 0,
    this.onWeekday = 1,
    this.onMonthDay = 1,
  });
  final bool enabled;
  final int days;
  final String localFolder;
  final bool drive;
  final DateTime? localAt;
  final DateTime? driveAt;
  final String localError;
  final String driveError;
  final String revision;
  final String mode;
  final int hours, atHour, atMinute, onWeekday, onMonthDay;

  DateTime nextAfter(DateTime after) {
    if (mode == 'interval') return after.add(Duration(days: days));
    if (mode == 'hours') return after.add(Duration(hours: hours));
    final local = after.toLocal();
    DateTime day(int y, int m, int d) => DateTime(y, m, d, atHour, atMinute);
    if (mode == 'monthly') {
      DateTime month(int y, int m) {
        final first = DateTime(y, m);
        final lastDay = DateTime(first.year, first.month + 1, 0).day;
        return day(
          first.year,
          first.month,
          onMonthDay > lastDay ? lastDay : onMonthDay,
        );
      }

      final candidate = month(local.year, local.month);
      return candidate.isAfter(local)
          ? candidate
          : month(local.year, local.month + 1);
    }
    final delta = mode == 'weekly' ? (onWeekday - local.weekday + 7) % 7 : 0;
    final candidate = day(local.year, local.month, local.day + delta);
    return candidate.isAfter(local)
        ? candidate
        : day(
            local.year,
            local.month,
            local.day + delta + (mode == 'weekly' ? 7 : 1),
          );
  }

  bool due(DateTime? last, DateTime now, {bool force = false}) =>
      enabled &&
      (force || last == null || !now.toUtc().isBefore(nextAfter(last).toUtc()));
  bool localDue(DateTime now, {bool force = false}) =>
      localFolder.isNotEmpty && due(localAt, now, force: force);
  bool driveDue(DateTime now, {bool force = false}) =>
      drive && due(driveAt, now, force: force);

  /// Android measures job delays with a monotonic clock. A small wall-clock
  /// correction can wake the worker just before the selected backup time.
  /// Wait for a nearby deadline instead of skipping the whole daily run.
  Duration earlyWorkerDelay(DateTime now) {
    if (!enabled) return Duration.zero;
    final lastRuns = <DateTime?>[
      if (localFolder.isNotEmpty) localAt,
      if (drive) driveAt,
    ];
    if (lastRuns.isEmpty || lastRuns.any((last) => last == null)) {
      return Duration.zero;
    }
    final waits = [
      for (final last in lastRuns)
        nextAfter(last!).toUtc().difference(now.toUtc()),
    ]..sort();
    final wait = waits.first;
    return wait > Duration.zero && wait <= const Duration(minutes: 1)
        ? wait
        : Duration.zero;
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'days': days,
    'localFolder': localFolder,
    'drive': drive,
    'localAt': localAt?.toUtc().toIso8601String(),
    'driveAt': driveAt?.toUtc().toIso8601String(),
    'localError': localError,
    'driveError': driveError,
    'revision': revision,
    'mode': mode,
    'hours': hours,
    'atHour': atHour,
    'atMinute': atMinute,
    'onWeekday': onWeekday,
    'onMonthDay': onMonthDay,
  };
  factory BackupSchedule.fromJson(Map<String, dynamic> j) => BackupSchedule(
    enabled: j['enabled'] == true,
    days: j['days'] == 7 ? 7 : 1,
    localFolder: '${j['localFolder'] ?? ''}',
    drive: j['drive'] == true,
    localAt: DateTime.tryParse('${j['localAt']}'),
    driveAt: DateTime.tryParse('${j['driveAt']}'),
    localError: '${j['localError'] ?? ''}',
    driveError: '${j['driveError'] ?? ''}',
    revision: '${j['revision'] ?? ''}',
    mode: ['hours', 'daily', 'weekly', 'monthly'].contains(j['mode'])
        ? '${j['mode']}'
        : 'interval',
    hours: (j['hours'] as num?)?.toInt().clamp(1, 24) ?? 6,
    atHour: (j['atHour'] as num?)?.toInt().clamp(0, 23) ?? 21,
    atMinute: (j['atMinute'] as num?)?.toInt().clamp(0, 59) ?? 0,
    onWeekday: (j['onWeekday'] as num?)?.toInt().clamp(1, 7) ?? 1,
    onMonthDay: (j['onMonthDay'] as num?)?.toInt().clamp(1, 31) ?? 1,
  );
  BackupSchedule result({
    DateTime? localAt,
    DateTime? driveAt,
    String? localError,
    String? driveError,
  }) => BackupSchedule(
    enabled: enabled,
    days: days,
    localFolder: localFolder,
    drive: drive,
    localAt: localAt ?? this.localAt,
    driveAt: driveAt ?? this.driveAt,
    localError: localError ?? this.localError,
    driveError: driveError ?? this.driveError,
    revision: revision,
    mode: mode,
    hours: hours,
    atHour: atHour,
    atMinute: atMinute,
    onWeekday: onWeekday,
    onMonthDay: onMonthDay,
  );
}

/// A failed destination is retried independently; success is recorded only after its write completes.
Future<BackupSchedule> runBackupDestinations({
  required BackupSchedule schedule,
  required DateTime now,
  required Future<String> Function() createEncrypted,
  required Future<void> Function(String) saveLocal,
  required Future<void> Function(String) saveDrive,
  bool force = false,
}) async {
  final local = schedule.localDue(now, force: force);
  final drive = schedule.driveDue(now, force: force);
  if (!local && !drive) return schedule;
  final text = await createEncrypted();
  var result = schedule;
  if (local) {
    try {
      await saveLocal(text);
      result = result.result(localAt: now.toUtc(), localError: '');
    } catch (_) {
      result = result.result(localError: 'folder');
    }
  }
  if (drive) {
    try {
      await saveDrive(text);
      result = result.result(driveAt: now.toUtc(), driveError: '');
    } catch (_) {
      result = result.result(driveError: 'drive');
    }
  }
  return result;
}
