import 'package:flutter/material.dart';

import '../../shared/calendar_nav.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/credit_ledger.dart';
import '../../core/format.dart';
import '../../core/loans.dart';
import '../../core/i18n.dart';
import '../../core/personal_credit_store.dart';
import '../../core/rate_presets.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../ledger/ledger_extras.dart';
import '../../state/providers.dart';

/// Credit manager: money I lent to people or businesses, and money I borrowed. Recorded by hand, on this phone.
/// Separate from the customer book (Customers) and from bank, FD, SIP and savings balances.
class PersonalCreditScreen extends StatefulWidget {
  const PersonalCreditScreen({super.key});

  @override
  State<PersonalCreditScreen> createState() => _PersonalCreditScreenState();
}

class _PersonalCreditScreenState extends State<PersonalCreditScreen> {
  List<CreditAccount> _items = const [];
  // Loans still to repay, kept on the Loans screen. Shown here as money borrowed, read-only.
  List<Loan> _loansOwed = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await PersonalCreditStore.load();
    final loans = await LoanStore.load();
    if (!mounted) return;
    setState(() {
      _items = list;
      _loansOwed = [
        for (final l in loans)
          if (l.outstandingCents() > 0) l,
      ];
      _loaded = true;
    });
  }

  Future<void> _write(List<CreditAccount> next) async {
    setState(() => _items = next);
    await PersonalCreditStore.save(next);
  }

  Future<void> _add() async {
    final item = await FormSheet.show<CreditAccount>(
      context,
      title: tr('ledger_pc_add_title'),
      child: const _PersonalForm(),
    );
    if (item == null) return;
    await _write([..._items, item]);
  }

  Future<void> _open(CreditAccount a) async {
    await FormSheet.show<void>(
      context,
      title: a.name,
      child: _PersonalDetail(
        account: a,
        onChanged: (updated) =>
            _write([for (final x in _items) x.id == updated.id ? updated : x]),
        onDelete: () => _write([
          for (final x in _items)
            if (x.id != a.id) x,
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final today = DateTime.now();
    final t = personalCreditTotals(_items, today);
    final loansOwedCents = _loansOwed.fold<int>(
      0,
      (s, l) => s + l.outstandingCents(),
    );
    final lent = [
      for (final a in _items)
        if (!a.iOwe) a,
    ];
    final borrowed = [
      for (final a in _items)
        if (a.iOwe) a,
    ];
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('ledger_pc_title'))),
      floatingActionButton: _loaded
          ? FloatingActionButton.extended(
              onPressed: _add,
              icon: const Icon(Icons.add_rounded),
              label: Text(tr('nav_add')),
            )
          : null,
      body: !_loaded
          ? const LoadingBox()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                MonovaCard(
                  gradient: c.hero,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('ledger_pc_net'),
                        style: TextStyle(
                          color: c.onAccent.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        money(t.net / 100),
                        style: TextStyle(
                          color: c.onAccent,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _figure(
                              tr('ledger_pc_to_receive'),
                              money(t.toReceive / 100),
                              c,
                            ),
                          ),
                          Expanded(
                            child: _figure(
                              tr('ledger_pc_to_pay'),
                              money((t.toPay + loansOwedCents) / 100),
                              c,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SectionTitle(tr('ledger_pc_money_lent')),
                const SizedBox(height: 8),
                if (lent.isEmpty)
                  Text(
                    tr('ledger_pc_nothing_lent'),
                    style: TextStyle(color: c.muted),
                  )
                else
                  for (final a in lent) ...[
                    _tile(a, today, c),
                    const SizedBox(height: 8),
                  ],
                const SizedBox(height: 16),
                SectionTitle(tr('ledger_pc_money_borrowed')),
                const SizedBox(height: 8),
                if (borrowed.isEmpty && _loansOwed.isEmpty)
                  Text(
                    tr('ledger_pc_nothing_borrowed'),
                    style: TextStyle(color: c.muted),
                  )
                else ...[
                  for (final a in borrowed) ...[
                    _tile(a, today, c),
                    const SizedBox(height: 8),
                  ],
                  for (final l in _loansOwed) ...[
                    _loanTile(l, c),
                    const SizedBox(height: 8),
                  ],
                ],
                const SizedBox(height: 16),
                const _ServerBalances(),
                const SizedBox(height: 12),
                Text(
                  tr('ledger_pc_footer'),
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ],
            ),
    );
  }

  Widget _figure(String label, String value, MonovaColors c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          color: c.onAccent.withValues(alpha: 0.85),
          fontSize: 12,
        ),
      ),
      Text(
        value,
        style: TextStyle(color: c.onAccent, fontWeight: FontWeight.w800),
      ),
    ],
  );

  Widget _loanTile(Loan l, MonovaColors c) {
    return MonovaCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  tr('money_loans'),
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            money(l.outstandingCents() / 100),
            style: TextStyle(
              color: c.expense,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(CreditAccount a, DateTime today, MonovaColors c) {
    final total = accountTotalCents(a, today);
    final party = a.partyType == 'thirdParty'
        ? tr('ledger_pc_party_third')
        : tr('ledger_pc_party_person');
    final rate = a.annualRatePercent == 0
        ? tr('ledger_pc_no_interest')
        : trf('ledger_pc_rate_simple', {'rate': a.annualRatePercent});
    return MonovaCard(
      padding: const EdgeInsets.all(12),
      onTap: () => _open(a),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '$party · $rate',
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            money(total / 100),
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: a.iOwe ? c.expense : c.income,
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonalForm extends StatefulWidget {
  const _PersonalForm();

  @override
  State<_PersonalForm> createState() => _PersonalFormState();
}

class _PersonalFormState extends State<_PersonalForm> {
  bool _iLent = true;
  String _party = 'person';
  DateTime _date = DateTime.now();
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _rate = TextEditingController(text: '0');
  bool _useInterest = false;
  final _notes = TextEditingController();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _rate.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await pickDate(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _save() {
    final name = _name.text.trim();
    final amount = parseAmount(_amount.text);
    final rate = _useInterest ? double.tryParse(_rate.text.trim()) : 0.0;
    String? problem;
    if (name.isEmpty) {
      problem = tr('ledger_pc_err_name');
    } else if (amount == null) {
      problem = tr('ledger_pc_err_amount');
    } else if (rate == null ||
        !rate.isFinite ||
        rate < 0 ||
        (_useInterest && rate == 0)) {
      problem = tr('ledger_pc_err_rate');
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final cents = (amount! * 100).round();
    final day = DateTime(_date.year, _date.month, _date.day);
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    Navigator.pop(
      context,
      CreditAccount(
        id: id,
        name: name,
        phone: '',
        annualRatePercent: rate!,
        compound: false,
        iOwe: !_iLent,
        partyType: _party,
        bills: [
          CreditBill(
            id: '${id}b',
            date: day,
            billerName: name,
            description: _notes.text.trim().isEmpty
                ? (_iLent ? 'Lent' : 'Borrowed')
                : _notes.text.trim(),
            amountCents: cents,
            finalCents: cents,
            notes: _notes.text.trim(),
          ),
        ],
        payments: const [],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(tr('ledger_pc_i_lent')),
                selected: _iLent,
                onSelected: (_) => setState(() => _iLent = true),
              ),
              ChoiceChip(
                label: Text(tr('ledger_pc_i_borrowed')),
                selected: !_iLent,
                onSelected: (_) => setState(() => _iLent = false),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(tr('ledger_pc_a_person')),
                selected: _party == 'person',
                onSelected: (_) => setState(() => _party = 'person'),
              ),
              ChoiceChip(
                label: Text(tr('ledger_pc_a_third')),
                selected: _party == 'thirdParty',
                onSelected: (_) => setState(() => _party = 'thirdParty'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(onChanged: (_) => _clearError(), 
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: _party == 'person'
                  ? tr('ledger_pc_name_person')
                  : tr('ledger_pc_name_business'),
            ),
          ),
          const SizedBox(height: 12),
          TextField(onChanged: (_) => _clearError(), 
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: tr('ledger_pc_amount_inr')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.event_rounded, size: 18),
            label: Text(trf('ledger_pc_date', {'date': dayLabel(_date)})),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('safe_interest')),
            value: _useInterest,
            onChanged: (v) => setState(() {
              _useInterest = v;
              _error = null;
            }),
          ),
          if (_useInterest) ...[
            RatePresets(controller: _rate),
            const SizedBox(height: 8),
            TextField(onChanged: (_) => _clearError(), 
              controller: _rate,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                label: MonovaFieldLabel(tr('fin_interest_year')),
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(onChanged: (_) => _clearError(), 
            controller: _notes,
            decoration: InputDecoration(labelText: tr('ledger_pc_notes')),
          ),
          FormErrorLine(_error, gap: 8),
          const SizedBox(height: 14),
          FilledButton(onPressed: _save, child: Text(tr('common_save'))),
        ],
      ),
    );
  }
}

class _PersonalDetail extends StatefulWidget {
  const _PersonalDetail({
    required this.account,
    required this.onChanged,
    required this.onDelete,
  });

  final CreditAccount account;
  final Future<void> Function(CreditAccount) onChanged;
  final Future<void> Function() onDelete;

  @override
  State<_PersonalDetail> createState() => _PersonalDetailState();
}

class _PersonalDetailState extends State<_PersonalDetail> {
  late CreditAccount _account = widget.account;

  Future<void> _repay() async {
    final p = await FormSheet.show<CreditPayment>(
      context,
      title: _account.iOwe
          ? tr('ledger_pc_rec_paid')
          : tr('ledger_pc_rec_received'),
      child: const _RepaymentForm(),
    );
    if (p == null) return;
    final updated = _account.copyWith(payments: [..._account.payments, p]);
    setState(() => _account = updated);
    await widget.onChanged(updated);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('ledger_pc_del_title')),
        content: Text(trf('ledger_pc_del_msg', {'name': _account.name})),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('common_cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('common_delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await widget.onDelete();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final today = DateTime.now();
    final s = computeStatement(_account, today);
    final principal = _account.bills.fold<int>(0, (x, b) => x + b.finalCents);
    final repaid = _account.payments.fold<int>(0, (x, p) => x + p.cents);
    final outstanding = accountTotalCents(_account, today);
    final payments = [..._account.payments]
      ..sort((a, b) => b.date.compareTo(a.date));
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            trf('ledger_pc_summary_line', {
              'kind': _account.iOwe
                  ? tr('ledger_pc_kind_borrowed')
                  : tr('ledger_pc_kind_lent'),
              'party': _account.partyType == 'thirdParty'
                  ? tr('ledger_pc_party_third')
                  : tr('ledger_pc_party_person'),
              'rate': _account.annualRatePercent == 0
                  ? tr('ledger_pc_no_interest')
                  : trf('ledger_pc_rate_simple', {
                      'rate': _account.annualRatePercent,
                    }),
            }),
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
          const SizedBox(height: 10),
          _row(tr('ledger_acc_amount'), money(principal / 100), c),
          _row(tr('ledger_pc_repaid'), money(repaid / 100), c),
          _row(
            tr('ledger_pc_interest_so_far'),
            money(s.interestCents / 100),
            c,
          ),
          _row(
            _account.iOwe
                ? tr('ledger_pc_still_owe')
                : tr('ledger_pc_still_receive'),
            money(outstanding / 100),
            c,
            strong: true,
          ),
          const SizedBox(height: 12),
          PromissoryNoteCard(
            account: _account,
            onChanged: (updated) async {
              setState(() => _account = updated);
              await widget.onChanged(updated);
            },
          ),
          const SizedBox(height: 12),
          Text(
            tr('ledger_pc_repayments'),
            style: TextStyle(color: c.muted, fontWeight: FontWeight.w700),
          ),
          if (payments.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                tr('ledger_pc_none'),
                style: TextStyle(color: c.muted),
              ),
            )
          else
            for (final p in payments)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(money(p.cents / 100)),
                subtitle: Text(
                  '${dayLabel(p.date)}${p.note.isEmpty ? '' : ' · ${p.note}'}',
                ),
              ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _repay,
            icon: const Icon(Icons.payments_rounded),
            label: Text(
              _account.iOwe
                  ? tr('ledger_pc_rec_paid')
                  : tr('ledger_pc_rec_received'),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _delete,
            style: OutlinedButton.styleFrom(foregroundColor: c.expense),
            icon: const Icon(Icons.delete_outline_rounded),
            label: Text(tr('ledger_pc_delete_entry')),
          ),
        ],
      ),
    );
  }

  Widget _row(
    String label,
    String value,
    MonovaColors c, {
    bool strong = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(color: c.muted)),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class _RepaymentForm extends StatefulWidget {
  const _RepaymentForm();

  @override
  State<_RepaymentForm> createState() => _RepaymentFormState();
}

class _RepaymentFormState extends State<_RepaymentForm> {
  DateTime _date = DateTime.now();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final amount = parseAmount(_amount.text);
    if (amount == null) {
      setState(() => _error = tr('ledger_pc_err_amount'));
      return;
    }
    Navigator.pop(
      context,
      CreditPayment(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        date: DateTime(_date.year, _date.month, _date.day),
        cents: (amount * 100).round(),
        note: _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(onChanged: (_) => _clearError(), 
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: tr('ledger_pc_amount_inr')),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await pickDate(
              context: context,
              initialDate: _date,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );
            if (picked != null) setState(() => _date = picked);
          },
          icon: const Icon(Icons.event_rounded, size: 18),
          label: Text(trf('ledger_pc_date', {'date': dayLabel(_date)})),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _note,
          decoration: InputDecoration(labelText: tr('ledger_pc_note')),
        ),
        FormErrorLine(_error, gap: 8),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(tr('common_save'))),
      ],
    );
  }
}

/// Bank, FD, SIP and savings balances from the server, read-only. They are not part of the lent and borrowed totals.
/// Offline builds have no server, so they show a short explanation instead.
class _ServerBalances extends ConsumerWidget {
  const _ServerBalances();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.monova;
    final header = Text(
      tr('ledger_pc_server_header'),
      style: Theme.of(context).textTheme.titleMedium,
    );
    if (ApiConfig.offline) {
      return MonovaCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            const SizedBox(height: 6),
            Text(
              tr('ledger_pc_offline_msg'),
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
          ],
        ),
      );
    }
    final accounts = ref.watch(accountsProvider);
    return MonovaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 8),
          accounts.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(8),
              child: LinearProgressIndicator(),
            ),
            error: (e, _) => Text(
              trf('ledger_pc_load_err', {'error': e}),
              style: TextStyle(color: c.expense, fontSize: 12),
            ),
            data: (list) => list.isEmpty
                ? Text(
                    tr('ledger_pc_no_server_accounts'),
                    style: TextStyle(color: c.muted, fontSize: 12),
                  )
                : Column(
                    children: [
                      for (final a in list)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  a.bankName.isEmpty
                                      ? a.name
                                      : '${a.name} · ${a.bankName}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                money(a.currentBalance),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
