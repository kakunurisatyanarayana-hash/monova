import 'package:material_ui/material_ui.dart';
import '../../core/i18n.dart';

import '../../core/format.dart';
import '../../core/loans.dart';
import '../../core/money_accounts.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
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
  List<MoneyAccount> _loanOwed = const [];
  int _idSeq = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await MoneyAccountStore.load();
    final history = await MoneyAccountStore.loadHistory();
    final loans = await LoanStore.load();
    if (mounted) {
      setState(() {
        _accounts = list;
        _history = history;
        // Loans still to repay are kept on the Loans screen. Show them here too, read-only.
        _loanOwed = [
          for (final l in loans)
            if (l.outstandingCents() > 0)
              MoneyAccount(
                id: 'loan-${l.id}',
                name: l.name,
                kind: MoneyAccountKind.loan,
                balanceCents: l.outstandingCents(),
              ),
        ];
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
          tr('macc_net_by_month'),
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
                    ? trf('macc_change', {'amount': _signed(months[i].netWorthCents - months[i + 1].netWorthCents)})
                    : tr('macc_first_month'),
                amount: money(months[i].netWorthCents / 100),
                amountColor: months[i].netWorthCents >= 0
                    ? c.income
                    : c.expense,
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          tr('macc_month_note'),
          style: TextStyle(color: c.muted, fontSize: 12),
        ),
      ],
    );
  }

  static List<String> get _monthNames => [
    for (var m = 1; m <= 12; m++) tr('home_mon_$m'),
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
        title: Text(trf('macc_delete_q', {'name': a.name})),
        content: Text(tr('macc_delete_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('common_cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('common_delete')),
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
      appBar: AppBar(title: MonovaPageTitle(tr('shell_accounts_balances'))),
      body: list == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                MonovaActionRow(
                  primary: MonovaAction(
                    label: tr('macc_add'),
                    onPressed: () => _edit(),
                  ),
                  secondary: const [],
                ),
                const SizedBox(height: 14),
                _summary(c, list),
                const SizedBox(height: 16),
                _section(
                  c,
                  tr('macc_have'),
                  list.where((a) => a.isAsset).toList(),
                ),
                const SizedBox(height: 16),
                _section(
                  c,
                  tr('macc_owe'),
                  list.where((a) => !a.isAsset).toList(),
                  readOnly: _loanOwed,
                ),
                if (_history.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _monthHistory(c),
                ],
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      tr('macc_empty_hint'),
                      style: TextStyle(color: c.muted),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _summary(MonovaColors c, List<MoneyAccount> list) {
    final n = buildNetWorth([...list, ..._loanOwed]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonovaHeroFigure(
          label: tr('macc_net_label'),
          value: money(n.netWorthCents / 100),
          color: n.netWorthCents >= 0 ? c.accentStart : c.expense,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: MonovaStatTile(
                label: tr('macc_you_have'),
                icon: Icons.account_balance_wallet_outlined,
                value: money(n.assetsCents / 100),
                color: c.income,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MonovaStatTile(
                label: tr('macc_you_owe'),
                icon: Icons.credit_card_outlined,
                value: money(n.liabilitiesCents / 100),
                color: c.expense,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MonovaStatTile(
                label: tr('macc_unused_credit'),
                icon: Icons.add_card_outlined,
                value: money(n.availableCreditCents / 100),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _section(
    MonovaColors c,
    String title,
    List<MoneyAccount> items, {
    List<MoneyAccount> readOnly = const [],
  }) {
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
        if (items.isEmpty && readOnly.isEmpty)
          Text(tr('macc_nothing'), style: TextStyle(color: c.muted))
        else ...[
          if (items.isNotEmpty)
            MonovaRecordGroup(
              children: [
                for (final a in items)
                  MonovaRecordRow(
                    letter: a.name.isEmpty ? '?' : a.name[0],
                    title: a.name,
                    subtitle:
                        a.kind == MoneyAccountKind.creditCard && a.limitCents > 0
                        ? trf('macc_used_of', {'kind': a.kind.label, 'used': money(a.balanceCents / 100), 'limit': money(a.limitCents / 100)})
                        : a.kind.label,
                    amount: money(a.balanceCents / 100),
                    amountColor: a.isAsset ? c.income : c.expense,
                    onTap: () => _edit(existing: a),
                    trailing: IconButton(
                      tooltip: tr('common_delete'),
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
          if (readOnly.isNotEmpty)
            MonovaRecordGroup(
              children: [
                for (final a in readOnly)
                  MonovaRecordRow(
                    letter: a.name.isEmpty ? '?' : a.name[0],
                    title: a.name,
                    subtitle: tr('money_loans'),
                    amount: money(a.balanceCents / 100),
                    amountColor: c.expense,
                  ),
              ],
            ),
        ],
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
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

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
        () => _error = tr('macc_err_name'),
      );
      return;
    }
    if (balance == null || balance < 0) {
      setState(
        () => _error = _kind.asset
            ? tr('macc_err_balance_asset')
            : tr('macc_err_balance_owe'),
      );
      return;
    }
    if (_kind == MoneyAccountKind.creditCard && limit > 0 && balance > limit) {
      setState(
        () => _error = tr('macc_err_limit'),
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
            ? tr('macc_add')
            : tr('macc_edit'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<MoneyAccountKind>(
              itemHeight: null,
              initialValue: _kind,
              isExpanded: true,
              menuMaxHeight: 320,
              decoration: InputDecoration(
                labelText: tr('macc_what_is_it'),
                isDense: true,
              ),
              items: [
                for (final k in MoneyAccountKind.values)
                  DropdownMenuItem(value: k, child: Text(k.label)),
              ],
              onChanged: (v) => setState(() => _kind = v ?? _kind),
            ),
            const SizedBox(height: 12),
            TextField(onChanged: (_) => _clearError(), 
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: tr('macc_name'),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            TextField(onChanged: (_) => _clearError(), 
              controller: _balance,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                label: MonovaFieldLabel(isCard
                    ? tr('macc_amount_used')
                    : (_kind.asset
                          ? tr('macc_balance_now')
                          : tr('macc_still_repay'))),
                isDense: true,
              ),
            ),
            if (isCard) ...[
              const SizedBox(height: 12),
              TextField(onChanged: (_) => _clearError(), 
                controller: _limit,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  label: MonovaFieldLabel(tr('macc_card_limit')),
                  isDense: true,
                ),
              ),
            ],
            FormErrorLine(_error),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('common_cancel')),
        ),
        FilledButton(onPressed: _save, child: Text(tr('common_save'))),
      ],
    );
  }
}
