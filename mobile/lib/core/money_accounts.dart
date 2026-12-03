import 'local_store.dart';

/// What kind of account or balance this is. Assets are money you have; liabilities are money you owe.
enum MoneyAccountKind {
  bank('Bank account', asset: true),
  savings('Savings', asset: true),
  cash('Cash in hand', asset: true),
  deposit('Fixed or recurring deposit', asset: true),
  otherIncome('Other income source', asset: true),
  creditCard('Credit card (amount used)', asset: false),
  loan('Loan (amount to repay)', asset: false),
  otherDebt('Other money owed', asset: false);

  const MoneyAccountKind(this.label, {required this.asset});
  final String label;
  final bool asset;
}

/// One manual entry: a bank balance, a savings amount, a card's used amount, a loan still to repay, and so on.
class MoneyAccount {
  const MoneyAccount({
    required this.id,
    required this.name,
    required this.kind,
    required this.balanceCents,
    this.limitCents = 0,
    this.note = '',
  });

  final String id;
  final String name;
  final MoneyAccountKind kind;

  /// For assets: the amount held. For liabilities: the amount owed (for a card, the amount used).
  final int balanceCents;

  /// For a credit card: the credit limit. Zero for other kinds.
  final int limitCents;

  final String note;

  bool get isAsset => kind.asset;

  /// For a card: how much of the limit is still free to use.
  int get availableCents =>
      limitCents > 0 ? (limitCents - balanceCents).clamp(0, limitCents) : 0;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    'balanceCents': balanceCents,
    'limitCents': limitCents,
    'note': note,
  };

  factory MoneyAccount.fromJson(Map<String, dynamic> j) => MoneyAccount(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    kind: MoneyAccountKind.values.firstWhere(
      (k) => k.name == j['kind'],
      orElse: () => MoneyAccountKind.bank,
    ),
    balanceCents: (j['balanceCents'] as num?)?.toInt() ?? 0,
    limitCents: (j['limitCents'] as num?)?.toInt() ?? 0,
    note: j['note'] as String? ?? '',
  );
}

/// Totals for the summary: what you have, what you owe, and the net worth between them.
class NetWorth {
  const NetWorth({
    required this.assetsCents,
    required this.liabilitiesCents,
    required this.availableCreditCents,
  });

  final int assetsCents;
  final int liabilitiesCents;

  /// Unused credit on cards. It is shown, but it is not money you have, so it is not in assets.
  final int availableCreditCents;

  int get netWorthCents => assetsCents - liabilitiesCents;
}

/// Adds up the manual entries. Pure, so it can be tested directly.
NetWorth buildNetWorth(List<MoneyAccount> accounts) {
  var assets = 0;
  var liabilities = 0;
  var available = 0;
  for (final a in accounts) {
    if (a.isAsset) {
      assets += a.balanceCents;
    } else {
      liabilities += a.balanceCents;
      available += a.availableCents;
    }
  }
  return NetWorth(
    assetsCents: assets,
    liabilitiesCents: liabilities,
    availableCreditCents: available,
  );
}

/// Net worth as it stood in one month. One snapshot per month, the latest saved in that month wins.
class NetWorthSnapshot {
  const NetWorthSnapshot({
    required this.month,
    required this.assetsCents,
    required this.liabilitiesCents,
  });

  /// Formatted as YYYY-MM.
  final String month;
  final int assetsCents;
  final int liabilitiesCents;

  int get netWorthCents => assetsCents - liabilitiesCents;

  Map<String, dynamic> toJson() => {
    'month': month,
    'assetsCents': assetsCents,
    'liabilitiesCents': liabilitiesCents,
  };

  factory NetWorthSnapshot.fromJson(Map<String, dynamic> j) => NetWorthSnapshot(
    month: j['month'] as String,
    assetsCents: (j['assetsCents'] as num?)?.toInt() ?? 0,
    liabilitiesCents: (j['liabilitiesCents'] as num?)?.toInt() ?? 0,
  );
}

/// Returns [history] with the snapshot for [now]'s month set to [n], sorted oldest first. Pure.
List<NetWorthSnapshot> recordNetWorthMonth(
  List<NetWorthSnapshot> history,
  DateTime now,
  NetWorth n,
) {
  final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
  final next = [
    for (final s in history)
      if (s.month != month) s,
    NetWorthSnapshot(
      month: month,
      assetsCents: n.assetsCents,
      liabilitiesCents: n.liabilitiesCents,
    ),
  ]..sort((a, b) => a.month.compareTo(b.month));
  return next;
}

/// Saves and loads the manual entries on this phone. Works without an account.
class MoneyAccountStore {
  MoneyAccountStore._();

  static const _key = 'monova.money_accounts';
  static const _historyKey = 'monova.net_worth_months';

  static Future<List<MoneyAccount>> load() async {
    final store = await LocalStore.open();
    return [for (final m in store.readList(_key)) MoneyAccount.fromJson(m)];
  }

  /// Oldest month first.
  static Future<List<NetWorthSnapshot>> loadHistory() async {
    final store = await LocalStore.open();
    return [
      for (final m in store.readList(_historyKey)) NetWorthSnapshot.fromJson(m),
    ];
  }

  static Future<void> save(List<MoneyAccount> accounts, {DateTime? now}) async {
    final store = await LocalStore.open();
    await store.writeList(_key, [for (final a in accounts) a.toJson()]);
    final history = recordNetWorthMonth(
      [
        for (final m in store.readList(_historyKey))
          NetWorthSnapshot.fromJson(m),
      ],
      now ?? DateTime.now(),
      buildNetWorth(accounts),
    );
    await store.writeList(_historyKey, [for (final s in history) s.toJson()]);
  }
}
