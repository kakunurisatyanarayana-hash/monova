import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/data/db/drift_ledger_repository.dart';
import 'package:monova_app/data/db/monova_database.dart';

CreditAccount sample() => CreditAccount(
  id: 'cust-1',
  name: 'Ravi',
  phone: '+919848012345',
  annualRatePercent: 24,
  compound: false,
  bills: [
    CreditBill(
      id: 'bill-1',
      date: DateTime(2026, 1, 5),
      billerName: 'Ravi',
      description: 'Urea 2 bags',
      amountCents: 100000,
      finalCents: 100000,
      notes: 'Cash later',
      edits: [
        BillEdit(
          at: DateTime(2026, 1, 6, 10),
          reason: 'Wrong amount written',
          before: 'old',
          after: 'new',
        ),
      ],
    ),
  ],
  payments: [
    CreditPayment(
      id: 'pay-1',
      date: DateTime(2026, 2, 1),
      cents: 30000,
      note: 'Part payment',
      billId: 'bill-1',
    ),
  ],
);

void main() {
  late MonovaDatabase db;
  late DriftLedgerRepository repo;

  setUp(() {
    db = MonovaDatabase(NativeDatabase.memory());
    repo = DriftLedgerRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('repeated saves never duplicate bill or payment history', () async {
    final account = sample();
    final payment = CreditPayment(
      id: 'pay-2',
      date: DateTime(2026, 1, 15),
      cents: 500,
      note: '',
      edits: account.bills.single.edits,
    );
    await repo.saveAll([
      account.copyWith(payments: [payment]),
    ]);
    for (var i = 0; i < 3; i++) {
      await repo.saveAll(await repo.loadAll());
    }
    final saved = (await repo.loadAll()).single;
    expect(saved.bills.single.edits, hasLength(1));
    expect(saved.payments.single.edits, hasLength(1));
    expect(await db.select(db.edits).get(), hasLength(2));
  });

  test(
    'rejects a stale edit or deletion and preserves unrelated rows',
    () async {
      final initial = (await repo.changeAccount(null, sample()))!.single;
      final other = CreditAccount(
        id: 'cust-2',
        name: 'Anu',
        phone: '',
        annualRatePercent: 0,
        compound: false,
        bills: [],
        payments: [],
      );
      await repo.changeAccount(null, other);
      expect(await repo.changeAccount(null, other), isNull);
      final changed = await repo.changeAccount(
        initial,
        initial.copyWith(name: 'New'),
      );
      expect(changed!.map((a) => a.name), unorderedEquals(['Anu', 'New']));
      expect(
        await repo.changeAccount(initial, initial.copyWith(name: 'Old')),
        isNull,
      );
      expect(await repo.changeAccount(initial, null), isNull);
      final current = changed.firstWhere((a) => a.id == initial.id);
      expect((await repo.changeAccount(current, null))!.single.name, 'Anu');
      expect(await repo.changeAccount(current, current), isNull);
      expect((await repo.loadAll()).single.name, 'Anu');
    },
  );

  test('two edits from the same starting record cannot both win', () async {
    final initial = (await repo.changeAccount(null, sample()))!.single;
    final results = await Future.wait([
      repo.changeAccount(initial, initial.copyWith(name: 'A')),
      repo.changeAccount(initial, initial.copyWith(name: 'B')),
    ]);
    expect(results.whereType<List<CreditAccount>>(), hasLength(1));
    expect((await repo.loadAll()).single.name, anyOf('A', 'B'));
  });

  test(
    'a customer, its bills, payments and edits survive a save and reload',
    () async {
      await repo.saveAll([sample()]);
      final back = (await repo.loadAll()).single;
      expect(back.name, 'Ravi');
      expect(back.annualRatePercent, 24);
      expect(back.bills.single.finalCents, 100000);
      expect(back.bills.single.date, DateTime(2026, 1, 5));
      expect(back.bills.single.edits.single.reason, 'Wrong amount written');
      expect(back.payments.single.billId, 'bill-1');
      expect(back.payments.single.cents, 30000);
    },
  );

  test('totals are the same before the save and after the reload', () async {
    final original = sample();
    await repo.saveAll([original]);
    final back = (await repo.loadAll()).single;
    final day = DateTime(2026, 7, 5);
    expect(accountTotalCents(back, day), accountTotalCents(original, day));
  });

  test('a removed bill is removed, but its edit history is kept', () async {
    await repo.saveAll([sample()]);
    final without = sample();
    await repo.saveAll([
      CreditAccount(
        id: without.id,
        name: without.name,
        phone: without.phone,
        annualRatePercent: without.annualRatePercent,
        compound: false,
        bills: const [],
        payments: const [],
      ),
    ]);
    final back = (await repo.loadAll()).single;
    expect(back.bills, isEmpty);
    final edits = await db.select(db.edits).get();
    expect(
      edits.any((e) => e.targetId == 'bill-1'),
      isTrue,
      reason: 'history is never deleted by a save',
    );
  });

  test('a removed customer takes its bills and payments with it', () async {
    await repo.saveAll([sample()]);
    await repo.saveAll([]);
    expect(await repo.loadAll(), isEmpty);
    expect(await db.select(db.bills).get(), isEmpty);
    expect(await db.select(db.payments).get(), isEmpty);
  });
}
