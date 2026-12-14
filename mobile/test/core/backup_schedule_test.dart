import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/backup_schedule.dart';

void main() {
  test('early background worker waits for the daily wall-clock deadline', () {
    final s = BackupSchedule(
      enabled: true,
      mode: 'daily',
      atHour: 9,
      atMinute: 30,
      localFolder: 'shared-folder',
      drive: true,
      localAt: DateTime(2026, 12, 14, 9, 26),
      driveAt: DateTime(2026, 12, 14, 9, 26),
    );
    expect(
      s.earlyWorkerDelay(DateTime(2026, 12, 14, 9, 29, 59)),
      const Duration(seconds: 1),
    );
    expect(s.localDue(DateTime(2026, 12, 14, 9, 29, 59)), isFalse);
    expect(s.localDue(DateTime(2026, 12, 14, 9, 30)), isTrue);
    expect(s.earlyWorkerDelay(DateTime(2026, 12, 14, 9, 30)), Duration.zero);
    expect(s.earlyWorkerDelay(DateTime(2026, 12, 14, 9, 25)), Duration.zero);
  });
  test(
    'early worker never delays an already-due destination or a first backup',
    () {
      final s = BackupSchedule(
        enabled: true,
        mode: 'daily',
        atHour: 9,
        atMinute: 30,
        localFolder: 'shared-folder',
        drive: true,
        localAt: DateTime(2026, 12, 13, 9, 26),
        driveAt: DateTime(2026, 12, 14, 9, 26),
      );
      expect(
        s.earlyWorkerDelay(DateTime(2026, 12, 14, 9, 29, 59)),
        Duration.zero,
      );
      expect(
        const BackupSchedule(
          enabled: true,
          drive: true,
        ).earlyWorkerDelay(DateTime.now()),
        Duration.zero,
      );
      expect(
        const BackupSchedule(drive: true).earlyWorkerDelay(DateTime.now()),
        Duration.zero,
      );
    },
  );
  final now = DateTime.utc(2026, 12, 10, 10);
  test('daily schedule follows the selected local time', () {
    const s = BackupSchedule(
      enabled: true,
      mode: 'daily',
      atHour: 21,
      atMinute: 30,
    );
    expect(
      s.nextAfter(DateTime(2026, 12, 11, 10)),
      DateTime(2026, 12, 11, 21, 30),
    );
    expect(
      s.nextAfter(DateTime(2026, 12, 11, 22)),
      DateTime(2026, 12, 12, 21, 30),
    );
  });
  test(
    'weekly and monthly schedules handle selected weekdays and short months',
    () {
      const weekly = BackupSchedule(
        enabled: true,
        mode: 'weekly',
        onWeekday: DateTime.friday,
        atHour: 18,
      );
      expect(
        weekly.nextAfter(DateTime(2026, 12, 11, 19)),
        DateTime(2026, 12, 18, 18),
      );
      const monthly = BackupSchedule(
        enabled: true,
        mode: 'monthly',
        onMonthDay: 31,
        atHour: 18,
      );
      expect(
        monthly.nextAfter(DateTime(2027, 1, 31, 19)),
        DateTime(2027, 2, 28, 18),
      );
      expect(
        monthly.nextAfter(DateTime(2028, 1, 31, 19)),
        DateTime(2028, 2, 29, 18),
      );
    },
  );
  test('six-hour schedule supports more frequent backups', () {
    const s = BackupSchedule(
      enabled: true,
      mode: 'hours',
      hours: 6,
      drive: true,
    );
    expect(s.nextAfter(now), now.add(const Duration(hours: 6)));
    expect(
      s.result(driveAt: now).driveDue(now.add(const Duration(hours: 5))),
      isFalse,
    );
    expect(
      s.result(driveAt: now).driveDue(now.add(const Duration(hours: 6))),
      isTrue,
    );
  });
  test('daily and weekly schedules use elapsed UTC time and stay off until enabled', () {
    expect(
      const BackupSchedule(drive: true).driveDue(now, force: true),
      isFalse,
    );
    expect(
      BackupSchedule(
        enabled: true,
        drive: true,
        driveAt: now.subtract(const Duration(hours: 23)),
      ).driveDue(now),
      isFalse,
    );
    expect(
      BackupSchedule(
        enabled: true,
        drive: true,
        driveAt: now.subtract(const Duration(days: 1)),
      ).driveDue(now),
      isTrue,
    );
    expect(
      BackupSchedule(
        enabled: true,
        drive: true,
        days: 7,
        driveAt: now.subtract(const Duration(days: 6)),
      ).driveDue(now),
      isFalse,
    );
  });

  test('both destinations receive the same encrypted snapshot and get separate success dates', () async {
    var snapshots = 0;
    final saved = <String>[];
    final result = await runBackupDestinations(
      schedule: const BackupSchedule(
        enabled: true,
        localFolder: 'tree',
        drive: true,
      ),
      now: now,
      createEncrypted: () async {
        snapshots++;
        return 'encrypted';
      },
      saveLocal: (text) async {
        saved.add(text);
      },
      saveDrive: (text) async {
        saved.add(text);
      },
    );
    expect(snapshots, 1);
    expect(saved, ['encrypted', 'encrypted']);
    expect(result.localAt, now);
    expect(result.driveAt, now);
    expect(result.localError, isEmpty);
    expect(result.driveError, isEmpty);
  });

  test(
    'Drive failure does not prevent local backup and only Drive is retried',
    () async {
      var localWrites = 0;
      final first = await runBackupDestinations(
        schedule: const BackupSchedule(
          enabled: true,
          localFolder: 'tree',
          drive: true,
        ),
        now: now,
        createEncrypted: () async => 'encrypted',
        saveLocal: (_) async {
          localWrites++;
        },
        saveDrive: (_) async {
          throw StateError('offline');
        },
      );
      expect(first.localAt, now);
      expect(first.driveAt, isNull);
      expect(first.driveError, isNotEmpty);
      final retried = await runBackupDestinations(
        schedule: first,
        now: now.add(const Duration(minutes: 5)),
        createEncrypted: () async => 'encrypted',
        saveLocal: (_) async {
          localWrites++;
        },
        saveDrive: (_) async {},
      );
      expect(localWrites, 1);
      expect(retried.driveAt, now.add(const Duration(minutes: 5)));
      expect(retried.driveError, isEmpty);
    },
  );

  test('local failure still allows Drive backup and retains the previous local success', () async {
    final previous = now.subtract(const Duration(days: 2));
    final result = await runBackupDestinations(
      schedule: BackupSchedule(
        enabled: true,
        localFolder: 'tree',
        drive: true,
        localAt: previous,
      ),
      now: now,
      createEncrypted: () async => 'encrypted',
      saveLocal: (_) async {
        throw StateError('permission revoked');
      },
      saveDrive: (_) async {},
    );
    expect(result.localAt, previous);
    expect(result.localError, isNotEmpty);
    expect(result.driveAt, now);
  });

  test('a failed snapshot never writes either destination', () async {
    var writes = 0;
    await expectLater(
      runBackupDestinations(
        schedule: const BackupSchedule(
          enabled: true,
          localFolder: 'tree',
          drive: true,
        ),
        now: now,
        createEncrypted: () async =>
            throw const FormatException('damaged data'),
        saveLocal: (_) async {
          writes++;
        },
        saveDrive: (_) async {
          writes++;
        },
      ),
      throwsFormatException,
    );
    expect(writes, 0);
  });

  test(
    'settings preserve schedule revision and status without storing a password',
    () {
      final initial = BackupSchedule(
        enabled: true,
        days: 7,
        drive: true,
        localFolder: 'tree',
        driveAt: now,
        revision: 'new',
      );
      final result = BackupSchedule.fromJson(initial.toJson())
          .result(localError: 'folder');
      expect(result.days, 7);
      expect(result.revision, 'new');
      expect(result.toJson().keys, isNot(contains('password')));
      expect(result.driveAt, now);
    },
  );
}
