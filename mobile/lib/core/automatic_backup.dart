import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'backup_codec.dart';
import 'backup_schedule.dart';
import 'backup_snapshot.dart';
import 'backup_run_lock.dart';
import 'drive_backup.dart';

const _scheduleKey = 'monova.backup.schedule';
const _secretKey = 'monova.backup.passphrase';
const _task = 'monova-encrypted-backup';

@pragma('vm:entry-point')
void backupWorker() {
  Workmanager().executeTask((task, input) async {
    if (task != _task) return true;
    try {
      await AutomaticBackup.run(waitForDue: true);
      final result = await AutomaticBackup.load();
      return !result.enabled ||
          (result.localError.isEmpty && result.driveError.isEmpty);
    } catch (_) {
      return false;
    }
  });
}

class AutomaticBackup {
  static const _secure = FlutterSecureStorage();
  static const _folder = MethodChannel('monova/backup_folder');
  static bool _running = false;
  static bool _workerReady = false;
  static Timer? _timer;
  static bool get localSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<BackupSchedule> load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final raw = prefs.getString(_scheduleKey);
    return raw == null
        ? const BackupSchedule()
        : BackupSchedule.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  static Future<void> _save(BackupSchedule schedule) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_scheduleKey, jsonEncode(schedule.toJson())))
      throw StateError('Could not save backup settings.');
  }

  static Future<void> _saveResult(
    BackupSchedule started,
    BackupSchedule result,
  ) async {
    final current = await load();
    // Changing or disabling the schedule during an upload must never be undone by its late result.
    if (!current.enabled ||
        current.revision != started.revision ||
        current.days != started.days ||
        current.localFolder != started.localFolder ||
        current.drive != started.drive)
      return;
    await _save(result);
  }

  static Future<String?> chooseFolder() =>
      _folder.invokeMethod<String>('choose');

  static Future<void> configure(
    BackupSchedule schedule, {
    String? passphrase,
  }) async {
    if (schedule.enabled && schedule.localFolder.isEmpty && !schedule.drive)
      throw ArgumentError('Choose a backup destination.');
    if (schedule.enabled && passphrase == null && !await hasPassword()) {
      throw StateError('Set a recovery password before enabling backups.');
    }
    schedule = BackupSchedule.fromJson({
      ...schedule.toJson(),
      'revision': DateTime.now().microsecondsSinceEpoch.toString(),
      if (passphrase != null) ...{'localAt': null, 'driveAt': null},
    });
    if (schedule.enabled && passphrase != null) {
      if (passphrase.length < 8)
        throw ArgumentError('Use at least 8 characters.');
      await _secure.write(key: _secretKey, value: passphrase);
    }
    await _save(schedule);
    await _scheduleWorker(schedule, replace: true);
  }

  static Future<void> _scheduleWorker(
    BackupSchedule schedule, {
    bool replace = false,
  }) async {
    if (!localSupported) return;
    if (!_workerReady) {
      await Workmanager().initialize(backupWorker);
      _workerReady = true;
    }
    if (!schedule.enabled) {
      await Workmanager().cancelByUniqueName(_task);
      return;
    }
    // No network constraint: a disconnected phone must still make its local backup.
    if (replace) await Workmanager().cancelByUniqueName(_task);
    final wait = schedule.nextAfter(DateTime.now()).difference(DateTime.now());
    await Workmanager().registerPeriodicTask(
      _task,
      _task,
      frequency: schedule.mode == 'hours'
          ? Duration(hours: schedule.hours)
          : Duration(days: schedule.mode == 'weekly' ? 7 : 1),
      initialDelay: wait.isNegative ? Duration.zero : wait,
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    );
  }

  static Future<void> start() async {
    final schedule = await load();
    await _scheduleWorker(schedule);
    _timer ??= Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(run().catchError((_) {})),
    );
    await run();
  }

  static Future<void> run({bool force = false, bool waitForDue = false}) async {
    if (_running) return;
    _running = true;
    try {
      await withBackupLock(() async {
        if (waitForDue && !force) {
          final delay = (await load()).earlyWorkerDelay(DateTime.now());
          if (delay > Duration.zero) await Future<void>.delayed(delay);
        }
        // Reload settings after waiting so edits or pausing are still respected.
        await _run(force: force);
      });
    } finally {
      _running = false;
    }
  }

  static Future<void> _run({bool force = false}) async {
    try {
      final schedule = await load();
      final now = DateTime.now().toUtc();
      if (!schedule.localDue(now, force: force) &&
          !schedule.driveDue(now, force: force))
        return;
      String? passphrase;
      try {
        passphrase = await _secure.read(key: _secretKey);
      } catch (_) {
        // A temporarily unavailable secure store must not produce a backup.
        passphrase = null;
      }
      final password = passphrase;
      if (password == null) {
        final failed = schedule.result(
          localError: schedule.localFolder.isEmpty ? '' : 'unlock',
          driveError: schedule.drive ? 'unlock' : '',
        );
        await _saveResult(schedule, failed);
        await _recordRun(
          schedule,
          failed,
          now,
          force: force,
        ).catchError((_) {});
        return;
      }
      final name =
          'MONOVA-${now.toIso8601String().replaceAll(':', '-')}.monova';
      try {
        final result = await runBackupDestinations(
          schedule: schedule,
          now: now,
          force: force,
          createEncrypted: () async =>
              BackupCodec.encrypt(await readBackupSnapshot(), password),
          saveLocal: (text) async {
            if (!localSupported)
              throw StateError('Folder backups need Android.');
            final saved = await _folder.invokeMethod<String>('save', {
              'directory': schedule.localFolder,
              'data': Uint8List.fromList(utf8.encode(text)),
              'fileName': name,
              'mimeType': 'application/octet-stream',
              'replace': false,
            });
            if (saved == null)
              throw StateError('The folder did not confirm the backup.');
          },
          saveDrive: (text) => DriveBackup.upload(text, name),
        );
        await _saveResult(schedule, result);
        await _recordRun(
          schedule,
          result,
          now,
          force: force,
        ).catchError((_) {});
      } catch (_) {
        final failed = schedule.result(
          localError: schedule.localFolder.isEmpty ? '' : 'data',
          driveError: schedule.drive ? 'data' : '',
        );
        await _saveResult(schedule, failed);
        await _recordRun(
          schedule,
          failed,
          now,
          force: force,
        ).catchError((_) {});
        rethrow;
      }
    } finally {}
  }

  static Future<bool> hasPassword() async =>
      await _secure.read(key: _secretKey) != null;
  static Future<void> rememberPassword(String password) async {
    if (password.length < 8) throw ArgumentError('Use at least 8 characters.');
    await _secure.write(key: _secretKey, value: password);
  }

  static Future<String> encryptedSnapshot() async {
    final password = await _secure.read(key: _secretKey);
    if (password == null) throw StateError('Set a recovery password first.');
    return withBackupLock(
      () async => BackupCodec.encrypt(await readBackupSnapshot(), password),
    );
  }

  static Future<List<Map<String, dynamic>>> history() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    // History is diagnostic metadata. A damaged row must not block recovery.
    try {
      final decoded = jsonDecode(
        prefs.getString('monova.backup.history') ?? '[]',
      );
      if (decoded is! List) return [];
      return [
        for (final row in decoded)
          if (row is Map && DateTime.tryParse('${row['at']}') != null)
            Map<String, dynamic>.from(row),
      ].take(30).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> recordFileExport({required bool confirmed}) async {
    final rows = await history();
    rows.insert(0, {
      'at': DateTime.now().toUtc().toIso8601String(),
      'kind': 'file',
      'confirmed': confirmed,
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'monova.backup.history',
      jsonEncode(rows.take(30).toList()),
    );
  }

  static Future<void> _recordRun(
    BackupSchedule before,
    BackupSchedule after,
    DateTime at, {
    bool force = false,
  }) async {
    final rows = await history();
    rows.insert(0, {
      'at': at.toIso8601String(),
      'local': before.localDue(at, force: force)
          ? (after.localError.isEmpty ? 'ok' : 'failed')
          : 'skipped',
      'drive': before.driveDue(at, force: force)
          ? (after.driveError.isEmpty ? 'ok' : 'failed')
          : 'skipped',
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'monova.backup.history',
      jsonEncode(rows.take(30).toList()),
    );
  }
}
