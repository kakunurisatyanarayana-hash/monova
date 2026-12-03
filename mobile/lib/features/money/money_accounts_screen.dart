import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/money_accounts.dart';
import '../../core/theme.dart';
import '../../core/ui/monova_components.dart';

/// Accounts and balances, entered by hand: bank and savings balances, deposits, cash, cards (amount used and limit),
/// loans still to repay, and other money owed. Works without an account. The summary shows net worth.
class MoneyAccountsScreen extends StatefulWidget {
  const MoneyAccountsScreen({super.key});

  @override
  State<MoneyAccountsScreen> createState() => _MoneyAccountsScreenState();
}

class _MoneyAccountsScreenState extends State<MoneyAccountsScreen> {
  List<MoneyAccount>? _accounts;
  List<NetWorthSnapshot> _history = const [];
  int _idSeq = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await MoneyAccountStore.load();
    final history = await MoneyAccountStore.loadHistory();
    if (mounted) {
      setState(() {
        _accounts = list;
        _history = history;
      });
    }
  }

  Future<void> _saveAll(List<MoneyAccount> list) async {
    setState(() => _accounts = list);
    await MoneyAccountStore.save(list);
    await _load();
  }

  Widget _monthHistory(MonovaColors c) {
    // Newest month first, each compared with the month before it.
    final months = _history.reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Net worth by month',
          style: TextStyle(
            color: c.ink,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 8),
        MonovaRecordGroup(
          children: [
            for (var i = 0; i < months.length; i++)
              MonovaRecordRow(
                letter: _monthName(months[i].month)[0],
                title: _monthName(months[i].month),
                subtitle: i + 1 < months.length
                    ? 'Change ${_signed(months[i].netWorthCents - months[i + 1].netWorthCents)} from last month'
                    : 'First month saved',
                amount: money(months[i].netWorthCents / 100),
                amountColor: months[i].netWorthCents >= 0
                    ? c.income
                    : c.expense,
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'A month is saved the first time you change an entry in it. Months before that are not shown.',
          style: TextStyle(color: c.muted, fontSize: 12),
        ),
      ],
    );
  }

  static const _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String _monthName(String ym) {
    final m = int.parse(ym.substring(5));
    return '${_monthNames[m - 1]} ${ym.substring(0, 4)}';
  }

  static String _signed(int cents) =>
      '${cents >= 0 ? '+' : '-'}${money(cents.abs() / 100)}';

  Future<void> _edit({MoneyAccount? existing}) async {
    final result = await showDialog<MoneyAccount>(
      context: context,
      builder: (_) => _AccountDialog(
        existing: existing,
        newId: () => 'm${DateTime.now().microsecondsSinceEpoch}${_idSeq++}',
      ),
    );
    if (result == null) return;
    final list = [...?_accounts];
    final at = list.indexWhere((a) => a.id == result.id);
    if (at >= 0) {
      list[at] = result;
    } else {
      list.add(result);
    }
    await _saveAll(list);
  }

  Future<void> _delete(MoneyAccount a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${a.name}?'),
        content: const Text('This entry is removed from your net worth.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _saveAll([
      for (final x in _accounts ?? const <MoneyAccount>[])
        if (x.id != a.id) x,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final list = _accounts;
    return Scaffold(
      appBar: AppBar(title: const Text('Accounts and balances')),
      body: list == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                MonovaActionRow(
                  primary: MonovaAction(
                    label: 'Add an account or balance',
                    onPressed: () => _edit(),
                  ),
                  secondary: const [],
                ),
                const SizedBox(height: 14),
                _summary(c, list),
                const SizedBox(height: 16),
                _section(
                  c,
                  'Money you have',
                  list.where((a) => a.isAsset).toList(),
                ),
                const SizedBox(height: 16),
                _section(
                  c,
                  'Money you owe',
                  list.where((a) => !a.isAsset).toList(),
                ),
                if (_history.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _monthHistory(c),
                ],
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'Add your bank and savings balances, cards and loans. Enter them as they are today; you can change them any time.',
                      style: TextStyle(color: c.muted),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _summary(MonovaColors c, List<MoneyAccount> list) {
    final n = buildNetWorth(list);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonovaHeroFigure(
          label: 'Net worth (what you have minus what you owe)',
          value: money(n.netWorthCents / 100),
          color: n.netWorthCents >= 0 ? c.accentStart : c.expense,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: MonovaStatTile(
                label: 'You have',
                icon: Icons.account_balance_wallet_outlined,
                value: money(n.assetsCents / 100),
                color: c.income,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MonovaStatTile(
                label: 'You owe',
                icon: Icons.credit_card_outlined,
                value: money(n.liabilitiesCents / 100),
                color: c.expense,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MonovaStatTile(
                label: 'Unused card credit',
                icon: Icons.add_card_outlined,
                value: money(n.availableCreditCents / 100),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _section(MonovaColors c, String title, List<MoneyAccount> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: TextStyle(
            color: c.ink,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          Text('Nothing here yet.', style: TextStyle(color: c.muted))
        else
          MonovaRecordGroup(
            children: [
              for (final a in items)
                MonovaRecordRow(
                  letter: a.name.isEmpty ? '?' : a.name[0],
                  title: a.name,
                  subtitle:
                      a.kind == MoneyAccountKind.creditCard && a.limitCents > 0
                      ? '${a.kind.label} · used ${money(a.balanceCents / 100)} of ${money(a.limitCents / 100)}'
                      : a.kind.label,
                  amount: money(a.balanceCents / 100),
                  amountColor: a.isAsset ? c.income : c.expense,
                  onTap: () => _edit(existing: a),
                  trailing: IconButton(
                    tooltip: 'Delete',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: c.muted,
                      size: 20,
                    ),
                    onPressed: () => _delete(a),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Add or edit one entry. Asks for the card limit only for a credit card.
class _AccountDialog extends StatefulWidget {
  const _AccountDialog({required this.newId, this.existing});

  final MoneyAccount? existing;
  final String Function() newId;

  @override
  State<_AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<_AccountDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _balance = TextEditingController(
    text: widget.existing == null
        ? ''
        : (widget.existing!.balanceCents / 100).toStringAsFixed(
            widget.existing!.balanceCents % 100 == 0 ? 0 : 2,
          ),
  );
  late final TextEditingController _limit = TextEditingController(
    text: widget.existing == null || widget.existing!.limitCents == 0
        ? ''
        : (widget.existing!.limitCents / 100).toStringAsFixed(0),
  );
  late MoneyAccountKind _kind = widget.existing?.kind ?? MoneyAccountKind.bank;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    _limit.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final balance = double.tryParse(_balance.text.trim());
    final limit = double.tryParse(_limit.text.trim()) ?? 0;
    if (name.isEmpty) {
      setState(
        () => _error = 'Type a name, for example "SBI savings" or "HDFC card".',
      );
      return;
    }
    if (balance == null || balance < 0) {
      setState(
        () => _error = _kind.asset
            ? 'Type the balance you have, as a number.'
            : 'Type the amount owed, as a number.',
      );
      return;
    }
    if (_kind == MoneyAccountKind.creditCard && limit > 0 && balance > limit) {
      setState(
        () => _error =
            'The amount used is more than the card limit. Check both numbers.',
      );
      return;
    }
    Navigator.pop(
      context,
      MoneyAccount(
        id: widget.existing?.id ?? widget.newId(),
        name: name,
        kind: _kind,
        balanceCents: (balance * 100).round(),
        limitCents: _kind == MoneyAccountKind.creditCard
            ? (limit * 100).round()
            : 0,
        note: widget.existing?.note ?? '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCard = _kind == MoneyAccountKind.creditCard;
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? 'Add an account or balance'
            : 'Edit this entry',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<MoneyAccountKind>(
              initialValue: _kind,
              isExpanded: true,
              menuMaxHeight: 320,
              decoration: const InputDecoration(
                labelText: 'What is it?',
                isDense: true,
              ),
              items: [
                for (final k in MoneyAccountKind.values)
                  DropdownMenuItem(value: k, child: Text(k.label)),
              ],
              onChanged: (v) => setState(() => _kind = v ?? _kind),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Name',
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _balance,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: isCard
                    ? 'Amount used now ₹'
                    : (_kind.asset
                          ? 'Balance now ₹'
                          : 'Amount still to repay ₹'),
                isDense: true,
              ),
            ),
            if (isCard) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _limit,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Card limit ₹',
                  isDense: true,
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
