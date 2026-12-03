import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/money_accounts.dart';

void main() {
  group('buildNetWorth', () {
    test('adds assets, subtracts what is owed, and keeps card credit out of assets', () {
      final n = buildNetWorth(const [
        MoneyAccount(id: '1', name: 'SBI', kind: MoneyAccountKind.bank, balanceCents: 500000),
        MoneyAccount(id: '2', name: 'FD', kind: MoneyAccountKind.deposit, balanceCents: 200000),
        MoneyAccount(id: '3', name: 'HDFC card', kind: MoneyAccountKind.creditCard, balanceCents: 30000, limitCents: 100000),
        MoneyAccount(id: '4', name: 'Home loan', kind: MoneyAccountKind.loan, balanceCents: 400000),
      ]);
      expect(n.assetsCents, 700000);
      expect(n.liabilitiesCents, 430000);
      expect(n.netWorthCents, 270000);
      expect(n.availableCreditCents, 70000);
    });

    test('empty list gives zero everywhere', () {
      final n = buildNetWorth(const []);
      expect(n.netWorthCents, 0);
      expect(n.availableCreditCents, 0);
    });

    test('a card with no limit has no available credit', () {
      final n = buildNetWorth(const [
        MoneyAccount(id: '1', name: 'Card', kind: MoneyAccountKind.creditCard, balanceCents: 5000),
      ]);
      expect(n.availableCreditCents, 0);
      expect(n.liabilitiesCents, 5000);
    });

    test('a card over its limit does not show negative available credit', () {
      const card = MoneyAccount(id: '1', name: 'Card', kind: MoneyAccountKind.creditCard, balanceCents: 120000, limitCents: 100000);
      expect(card.availableCents, 0);
    });
  });

  group('MoneyAccount json', () {
    test('round-trips every field', () {
      const a = MoneyAccount(
        id: 'abc',
        name: 'Axis card',
        kind: MoneyAccountKind.creditCard,
        balanceCents: 12345,
        limitCents: 200000,
        note: 'joint',
      );
      final back = MoneyAccount.fromJson(a.toJson());
      expect(back.id, 'abc');
      expect(back.name, 'Axis card');
      expect(back.kind, MoneyAccountKind.creditCard);
      expect(back.balanceCents, 12345);
      expect(back.limitCents, 200000);
      expect(back.note, 'joint');
    });

    test('an unknown kind falls back to bank', () {
      final a = MoneyAccount.fromJson({'id': 'x', 'name': 'Old', 'kind': 'something-else', 'balanceCents': 100});
      expect(a.kind, MoneyAccountKind.bank);
      expect(a.isAsset, isTrue);
    });
  });

  group('recordNetWorthMonth', () {
    const n1 = NetWorth(assetsCents: 1000, liabilitiesCents: 200, availableCreditCents: 0);
    const n2 = NetWorth(assetsCents: 5000, liabilitiesCents: 100, availableCreditCents: 0);

    test('adds a snapshot for the current month', () {
      final h = recordNetWorthMonth(const [], DateTime(2026, 12, 3), n1);
      expect(h.length, 1);
      expect(h.single.month, '2026-12');
      expect(h.single.netWorthCents, 800);
    });

    test('a second save in the same month replaces that month', () {
      final h1 = recordNetWorthMonth(const [], DateTime(2026, 12, 3), n1);
      final h2 = recordNetWorthMonth(h1, DateTime(2026, 12, 20), n2);
      expect(h2.length, 1);
      expect(h2.single.netWorthCents, 4900);
    });

    test('keeps months sorted oldest first', () {
      final h1 = recordNetWorthMonth(const [], DateTime(2026, 12, 3), n1);
      final h2 = recordNetWorthMonth(h1, DateTime(2026, 10, 5), n2);
      expect([for (final s in h2) s.month], ['2026-10', '2026-12']);
    });

    test('snapshot json round-trips', () {
      const s = NetWorthSnapshot(month: '2026-07', assetsCents: 9, liabilitiesCents: 4);
      final back = NetWorthSnapshot.fromJson(s.toJson());
      expect(back.month, '2026-07');
      expect(back.netWorthCents, 5);
    });
  });
}
