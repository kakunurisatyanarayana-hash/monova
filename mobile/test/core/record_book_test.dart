import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/backup_codec.dart';
import 'package:monova_app/core/business/business_profile.dart';
import 'package:monova_app/core/business/dining.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/entry_store.dart';
import 'package:monova_app/core/local_store.dart';
import 'package:monova_app/core/record_book.dart';
import 'package:monova_app/core/record_backup.dart';
import 'package:monova_app/data/db/open_db.dart';
import 'package:monova_app/data/db/monova_database.dart';
import 'package:monova_app/features/home/work_summary.dart';
import 'package:monova_app/core/format.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    RecordBook.selected.value = RecordBook.original;
  });
  tearDown(() => RecordBook.selected.value = RecordBook.original);
  test('legacy keys and same IDs survive switching, restart and encrypted reinstall', () async {
    final databases = <MonovaDatabase>[];
    void install() {
      final map = {
        for (final book in RecordBook.values)
          book: MonovaDatabase(NativeDatabase.memory()),
      };
      databases.addAll(map.values);
      setBookDatabasesForTest(map);
    }

    addTearDown(() async {
      setBookDatabasesForTest({});
      for (final db in databases) {
        await db.close();
      }
    });
    install();
    for (final book in RecordBook.values) {
      await book.activate();
      expect(await EntryStore.loadEntries(), isEmpty);
      expect(await CreditLedgerStore.load(), isEmpty);
      await EntryStore.saveEntries([
        MoneyEntry(
          id: 'same',
          income: true,
          title: book.name,
          category: 'Sale',
          cents: 100 + book.index,
          date: DateTime.now(),
        ),
      ]);
      await writeCustomerBook([
        CreditAccount(
          id: 'same',
          name: book.name,
          phone: '',
          annualRatePercent: 0,
          compound: false,
          iOwe: false,
          payments: const [],
          bills: const [],
        ).toJson(),
      ], book);
    }
    RecordBook.selected.value = RecordBook.original;
    await RecordBook.initialize();
    expect(RecordBook.current, RecordBook.business);
    final contents = BackupContents(
      records: {
        ...await readRecords(),
        for (final b in RecordBook.separate)
          b.customersKey: await readCustomerBook(b),
      },
      customerBook: await readCustomerBook(),
    );
    final data = await BackupCodec.encrypt(contents, 'test-only-phrase');
    SharedPreferences.setMockInitialValues({});
    install();
    await RecordBook.initialize();
    expect(RecordBook.current, RecordBook.original);
    final incoming = await BackupCodec.decrypt(data, 'test-only-phrase');
    final restored = mergeBackups(const BackupContents(), incoming).merged;
    await writeRecords(restored.records);
    await writeCustomerBook(restored.customerBook);
    for (final b in RecordBook.separate) {
      await writeCustomerBook(restored.records[b.customersKey]!, b);
    }
    for (final b in RecordBook.values) {
      await b.activate();
      expect((await EntryStore.loadEntries()).single.title, b.name);
      expect((await CreditLedgerStore.load()).single.name, b.name);
    }
    expect(mergeBackups(restored, incoming).customersAdded, 0);
    expect(mergeBackups(restored, incoming).recordsAdded, 0);
  });
  test(
    'every book key isolates writes and shared register scope still wins',
    () async {
      for (final b in RecordBook.values) {
        await b.activate();
        final store = await LocalStore.open();
        for (final key in bookKeys) {
          expect(store.readList(key), isEmpty, reason: key);
          await store.writeList(key, [
            {'id': 'same', 'owner': b.name},
          ]);
        }
      }
      final raw = await readRecords();
      for (final b in RecordBook.values) {
        for (final key in bookKeys) {
          expect(raw[b.key(key)]!.single['owner'], b.name);
        }
      }
      final team = <String, List<Map<String, dynamic>>>{entriesKey: []};
      await LocalStore.scoped(team, () async {
        await EntryStore.saveEntries([]);
      });
      expect(
        (await LocalStore.open()).readList(entriesKey).single['owner'],
        'business',
      );
    },
  );
  test(
    'restaurant uses actual checkout totals without posting duplicate income',
    () async {
      await RecordBook.business.activate();
      final now = DateTime.now();
      final sale = Ticket(
        id: 't',
        table: '1',
        guests: 1,
        lines: [OrderLine('Tea', 5000, 2)],
      ).checkout(Tender.cash, now);
      await DiningStore.save(sale);
      expect(
        (await workFigure(BusinessKind.restaurant, now)).value,
        money(100),
      );
      expect(await EntryStore.loadEntries(), isEmpty);
      await RecordBook.personal.activate();
      expect(await DiningStore.load(), isEmpty);
    },
  );
}
