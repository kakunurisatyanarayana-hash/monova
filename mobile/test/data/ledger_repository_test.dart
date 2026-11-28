import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/data/ledger_repository.dart';

CreditAccount sample(String id) => CreditAccount(
  id: id,
  name: 'Ravi',
  phone: '',
  annualRatePercent: 12,
  compound: false,
  bills: [
    CreditBill(
      id: '${id}b1',
      date: DateTime(2026, 1, 5),
      billerName: 'Ravi',
      description: 'Urea',
      amountCents: 100000,
      finalCents: 100000,
    ),
  ],
  payments: const [],
);

void main() {
  test('the in-memory repository returns what was saved, in order', () async {
    final repo = MemoryLedgerRepository();
    expect(await repo.loadAll(), isEmpty);
    await repo.saveAll([sample('a'), sample('b')]);
    final back = await repo.loadAll();
    expect(back.map((a) => a.id).toList(), ['a', 'b']);
    expect(back.first.bills.single.finalCents, 100000);
  });

  test(
    'a saved list does not change when the caller changes its own list later',
    () async {
      final repo = MemoryLedgerRepository();
      final list = [sample('a')];
      await repo.saveAll(list);
      list.clear();
      expect((await repo.loadAll()).length, 1);
    },
  );

  test('the same totals come back after a save and reload', () async {
    final repo = MemoryLedgerRepository();
    await repo.saveAll([sample('a')]);
    final before = accountTotalCents(sample('a'), DateTime(2026, 7, 5));
    final after = accountTotalCents(
      (await repo.loadAll()).single,
      DateTime(2026, 7, 5),
    );
    expect(after, before);
  });
}
