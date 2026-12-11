import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/backup_run_lock.dart';
import 'package:monova_app/data/db/monova_database.dart';

void main() {
  test(
    'backup and restore cannot overlap and failed work releases the lease',
    () async {
      final db = MonovaDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await withBackupLock(() async {
        await expectLater(
          withBackupLock(() async => 2, database: db),
          throwsStateError,
        );
      }, database: db);
      await expectLater(
        withBackupLock(() async => throw StateError('failed'), database: db),
        throwsStateError,
      );
      expect(await withBackupLock(() async => 3, database: db), 3);
    },
  );
}
