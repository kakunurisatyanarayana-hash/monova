import 'dart:math';

import 'package:drift/drift.dart';

import '../data/db/monova_database.dart';
import '../data/db/open_db.dart';

/// A shared lease serializes backup and restore across background isolates.
Future<T> withBackupLock<T>(
  Future<T> Function() action, {
  MonovaDatabase? database,
}) async {
  final db = database ?? openMonovaDatabase();
  await db.customStatement(
    'CREATE TABLE IF NOT EXISTS monova_backup_lease '
    '(name TEXT PRIMARY KEY, token TEXT NOT NULL, expires INTEGER NOT NULL)',
  );
  final now = DateTime.now().toUtc().millisecondsSinceEpoch;
  final token = '$now-${Random.secure().nextInt(1 << 30)}';
  final changed = await db.customUpdate(
    "INSERT INTO monova_backup_lease VALUES ('backup', ?, ?) "
    'ON CONFLICT(name) DO UPDATE SET token = excluded.token, expires = excluded.expires '
    'WHERE monova_backup_lease.expires < ?',
    variables: [
      Variable<String>(token),
      Variable<int>(now + const Duration(minutes: 20).inMilliseconds),
      Variable<int>(now),
    ],
  );
  if (changed != 1) throw StateError('A backup or restore is already running.');
  try {
    return await action();
  } finally {
    await db.customStatement(
      'DELETE FROM monova_backup_lease WHERE token = ?',
      [token],
    );
  }
}
