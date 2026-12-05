import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/backup_codec.dart';
import 'package:monova_app/core/record_backup.dart';

/// Farm data must survive: saved on one phone, backed up, and restored onto a fresh install.
void main() {
  tearDown(() => AgriStore.testStorage = null);

  test(
    'farm records come back on a fresh install after a backup and restore',
    () async {
      final oldPhone = MemoryAgriStorage();
      AgriStore.testStorage = oldPhone;
      await oldPhone.write(
        'monova.farm.customers',
        jsonEncode([
          {'id': 'c1', 'name': 'Ravi'},
        ]),
      );
      await oldPhone.write(
        'monova.farm.fields',
        jsonEncode([
          {'id': 'f1', 'name': 'North field'},
        ]),
      );
      // The sync queue must not be part of a backup.
      await oldPhone.write(
        'monova.farm.sync.outbox',
        jsonEncode([
          {'id': 'x'},
        ]),
      );

      final text = await BackupCodec.encrypt(
        BackupContents(farm: await readFarmRecords()),
        'a passphrase',
      );

      // Fresh install: nothing saved yet.
      final fresh = MemoryAgriStorage();
      AgriStore.testStorage = fresh;
      final incoming = await BackupCodec.decrypt(text, 'a passphrase');
      final result = mergeBackups(
        BackupContents(farm: await readFarmRecords()),
        incoming,
      );
      expect(result.recordsAdded, 2);
      await writeFarmRecords(result.merged.farm);

      final customers =
          jsonDecode((await fresh.read('monova.farm.customers'))!) as List;
      final fields =
          jsonDecode((await fresh.read('monova.farm.fields'))!) as List;
      expect(customers.single['name'], 'Ravi');
      expect(fields.single['name'], 'North field');
      expect(await fresh.read('monova.farm.sync.outbox'), isNull);
    },
  );

  test('a farm list that cannot be read stops the backup instead of leaving it out', () async {
    final device = MemoryAgriStorage();
    AgriStore.testStorage = device;
    await device.write('monova.farm.fields', jsonEncode({'not': 'a list'}));
    await expectLater(readFarmRecords(), throwsA(isA<StateError>()));
  });
}
