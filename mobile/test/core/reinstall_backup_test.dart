import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/backup_codec.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/card_store.dart';
import 'package:monova_app/core/entry_store.dart';
import 'package:monova_app/core/record_backup.dart';
import 'package:monova_app/data/db/drift_ledger_repository.dart';
import 'package:monova_app/data/db/monova_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('encrypted backups carry saved card photos and accept older photo-free records', () async {
    final card = CardRecord(
      id: 'photo-card',
      bank: 'Demo',
      network: '',
      last4: '1234',
      holder: 'Demo',
      expiryMonth: 1,
      expiryYear: 2030,
      updatedAt: DateTime(2026),
      photoBase64: 'ZGVtbyBwaG90bw==',
      photoType: 'image/png',
    );
    final restored = await BackupCodec.decrypt(
      await BackupCodec.encrypt(
        BackupContents(cards: [card]),
        'demo recovery password',
      ),
      'demo recovery password',
    );
    expect(restored.cards.single.photoBase64, card.photoBase64);
    expect(restored.cards.single.photoType, 'image/png');
    final old = BackupContents.fromJson({
      'format': 'monova-backup',
      'version': 5,
      'cards': [card.toJsonWithoutPhoto()],
    });
    expect(old.cards.single.hasPhoto, isFalse);
    expect(
      mergeBackups(
        BackupContents(cards: [card]),
        old,
      ).merged.cards.single.photoBase64,
      card.photoBase64,
    );
  });

  test('encrypted backup restores customer bills, partial payments and entries to a fresh install', () async {
    SharedPreferences.setMockInitialValues({});
    final sourceDb = MonovaDatabase(NativeDatabase.memory());
    final targetDb = MonovaDatabase(NativeDatabase.memory());
    addTearDown(sourceDb.close);
    addTearDown(targetDb.close);
    final source = DriftLedgerRepository(sourceDb);
    final target = DriftLedgerRepository(targetDb);
    final customer = CreditAccount(
      id: 'customer',
      name: 'Demo customer',
      phone: '',
      annualRatePercent: 0,
      compound: false,
      bills: [
        CreditBill(
          id: 'bill',
          date: DateTime(2026, 1, 1),
          billerName: 'Demo',
          description: 'Supplies',
          amountCents: 100000,
          finalCents: 100000,
        ),
      ],
      payments: [
        CreditPayment(
          id: 'payment',
          date: DateTime(2026, 2, 1),
          cents: 25000,
          note: 'Cash',
        ),
      ],
    );
    await source.saveAll([customer]);
    await writeRecords({
      entriesKey: [
        MoneyEntry(
          id: 'entry',
          income: true,
          title: 'Sale',
          category: 'Business income',
          cents: 20000,
          date: DateTime(2026, 1, 1),
        ).toJson(),
      ],
    });
    final backup = BackupContents(
      records: await readRecords(),
      customerBook: [for (final a in await source.loadAll()) a.toJson()],
    );
    final fileBytes = utf8.encode(
      await BackupCodec.encrypt(backup, 'demo recovery password'),
    );
    expect(utf8.decode(fileBytes), isNot(contains('Demo customer')));

    // A reinstall has empty preferences and a new SQLite database.
    SharedPreferences.setMockInitialValues({});
    final restored = await BackupCodec.decrypt(
      utf8.decode(fileBytes),
      'demo recovery password',
    );
    final merged = mergeBackups(const BackupContents(), restored);
    await writeRecords(merged.merged.records);
    await target.saveAll([
      for (final row in merged.merged.customerBook) CreditAccount.fromJson(row),
    ]);
    final account = (await target.loadAll()).single;
    expect(account.bills.single.id, 'bill');
    expect(account.payments.single.cents, 25000);
    expect(accountTotalCents(account, DateTime(2029, 1, 1)), 75000);
    expect((await EntryStore.loadEntries()).single.cents, 20000);
    final repeated = mergeBackups(merged.merged, restored);
    expect(repeated.customersAdded, 0);
    expect(repeated.recordsAdded, 0);
  });

  test(
    'damaged records stop a backup instead of silently omitting customer data',
    () async {
      SharedPreferences.setMockInitialValues({entriesKey: '[damaged data'});
      await expectLater(readRecords(), throwsA(isA<FormatException>()));
      expect(
        (await SharedPreferences.getInstance()).getString(entriesKey),
        '[damaged data',
      );
    },
  );

  test(
    'a newer backup format cannot be partially restored by an older app',
    () {
      expect(
        () => BackupContents.fromJson({
          'format': 'monova-backup',
          'version': 999,
        }),
        throwsA(isA<BackupException>()),
      );
    },
  );
}
