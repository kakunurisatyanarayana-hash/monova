import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/automatic_backup.dart';
import 'package:monova_app/core/backup_schedule.dart';
import 'package:monova_app/core/backup_snapshot.dart';
import 'package:monova_app/core/vault_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test(
    'damaged saved vault stops backup reads instead of becoming empty',
    () async {
      FlutterSecureStorage.setMockInitialValues({'monova.vault': '{broken'});
      await expectLater(VaultStore.load(), throwsFormatException);
      await expectLater(readBackupSnapshot(), throwsFormatException);
      expect(
        await const FlutterSecureStorage().read(key: 'monova.vault'),
        '{broken',
      );
    },
  );

  test(
    'enabling backup without a recovery password cannot save enabled settings',
    () async {
      await expectLater(
        AutomaticBackup.configure(
          const BackupSchedule(enabled: true, drive: true),
        ),
        throwsStateError,
      );
      expect((await AutomaticBackup.load()).enabled, isFalse);
    },
  );

  test(
    'damaged history rows do not block reading valid recovery status',
    () async {
      SharedPreferences.setMockInitialValues({
        'monova.backup.history': jsonEncode([
          {'at': '2026-12-12T10:00:00Z', 'local': 'ok'},
          {'at': 'invalid'},
          null,
          7,
        ]),
      });
      expect(await AutomaticBackup.history(), hasLength(1));
    },
  );

  test('malformed diagnostic history does not block backup settings', () async {
    SharedPreferences.setMockInitialValues({
      'monova.backup.history': '{broken',
    });
    expect(await AutomaticBackup.history(), isEmpty);
    expect((await AutomaticBackup.load()).enabled, isFalse);
  });
}
