import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/entry_store.dart';
import 'package:monova_app/core/position.dart';

MoneyEntry _entry(String id, {required bool income, required int cents, required DateTime date}) => MoneyEntry(
      id: id,
      income: income,
      title: id,
      category: 'x',
      cents: cents,
      date: date,
    );

void main() {
  final today = DateTime(2026, 12, 3);

  test('net position is income minus spending, with this month shown separately', () {
    final p = buildPosition(
      entries: [
        _entry('salary', income: true, cents: 9000000, date: DateTime(2026, 12, 1)),
        _entry('chitti', income: false, cents: 500000, date: DateTime(2026, 12, 3)),
        _entry('old rent', income: false, cents: 200000, date: DateTime(2026, 11, 5)),
      ],
      accounts: const [],
      today: today,
    );
    expect(p.incomeCents, 9000000);
    expect(p.spentCents, 700000);
    expect(p.cashCents, 8300000);
    expect(p.netCents, 8300000);
    expect(p.monthIncomeCents, 9000000);
    expect(p.monthSpentCents, 500000);
    expect(p.monthLeftCents, 8500000);
  });

  test('with nothing recorded the position is zero', () {
    final p = buildPosition(entries: const [], accounts: const [], today: today);
    expect(p.netCents, 0);
    expect(p.receivableCents, 0);
    expect(p.payableCents, 0);
  });
}
