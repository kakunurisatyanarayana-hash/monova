import 'package:monova_app/core/input_rules.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/calendar_nav.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/providers.dart';

/// Money you owe (borrowings) and money owed to you (lendings), each with its outstanding balance and a repay or collect action.
class LendingScreen extends ConsumerStatefulWidget {
  const LendingScreen({super.key});

  @override
  ConsumerState<LendingScreen> createState() => _LendingScreenState();
}

class _LendingScreenState extends ConsumerState<LendingScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(tr('fin_lend_title')),
        bottom: TabBar(
          controller: _tabs,
          tabs: [Tab(text: tr('fin_i_owe')), Tab(text: tr('fin_owed_to_me'))],
        ),
      ),
      bottomNavigationBar: PageActionBar(
        backgroundColor: c.accentStart,
        foregroundColor: c.onAccent,
        onPressed: () => _tabs.index == 0
            ? FormSheet.show<void>(context, title: tr('fin_record_borrowing'), child: const _DebtForm())
            : FormSheet.show<void>(context, title: tr('fin_record_lending'), child: const _ReceivableForm()),
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('fin_record')),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [_DebtList(), _ReceivableList()],
      ),
    );
  }
}

class _DebtList extends ConsumerWidget {
  const _DebtList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debts = ref.watch(debtsProvider);
    final c = context.monova;
    return debts.when(
      loading: () => const LoadingBox(),
      error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(debtsProvider)),
      data: (list) {
        final open = list.where((d) => !d.isClosed).toList();
        final total = open.fold<double>(0, (s, d) => s + d.totalOutstanding);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            MonovaCard(
              child: Row(
                children: [
                  Expanded(child: Text(tr('fin_total_i_owe'), style: TextStyle(color: c.muted, fontWeight: FontWeight.w600))),
                  AmountText(money(total), tone: AmountTone.expense, size: 20),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (list.isEmpty)
              EmptyState(icon: Icons.handshake_rounded, title: tr('fin_no_borrowings'), message: tr('fin_no_borrowings_msg')),
            for (final d in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: MonovaCard(
                  onTap: d.isClosed ? null : () => FormSheet.show<void>(context, title: trf('fin_repay_to', {'name': d.counterparty}), child: _RepayForm(debt: d)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(d.counterparty, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                          Text(d.isClosed ? tr('fin_settled') : tr('fin_open'), style: TextStyle(color: d.isClosed ? c.income : c.warning, fontWeight: FontWeight.w700)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        d.annualRate > 0
                            ? trf('fin_borrowed_at', {'amount': money(d.principal), 'rate': d.annualRate.toStringAsFixed(1)})
                            : trf('fin_borrowed_free', {'amount': money(d.principal)}),
                        style: TextStyle(color: c.muted, fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      AmountText(trf('fin_outstanding', {'amount': money(d.totalOutstanding)}), tone: AmountTone.expense),
                      if (d.dueOn != null) ...[
                        const SizedBox(height: 4),
                        Text(trf('fin_due', {'date': dayLabel(d.dueOn!)}), style: TextStyle(color: c.muted, fontSize: 12)),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ReceivableList extends ConsumerWidget {
  const _ReceivableList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(receivablesProvider);
    final c = context.monova;
    return items.when(
      loading: () => const LoadingBox(),
      error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(receivablesProvider)),
      data: (list) {
        final total = list.where((r) => !r.isClosed).fold<double>(0, (s, r) => s + r.remaining);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            MonovaCard(
              child: Row(
                children: [
                  Expanded(child: Text(tr('fin_total_owed_me'), style: TextStyle(color: c.muted, fontWeight: FontWeight.w600))),
                  AmountText(money(total), tone: AmountTone.income, size: 20),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (list.isEmpty)
              EmptyState(icon: Icons.volunteer_activism_rounded, title: tr('fin_no_lendings'), message: tr('fin_no_lendings_msg')),
            for (final r in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: MonovaCard(
                  onTap: r.isClosed ? null : () => FormSheet.show<void>(context, title: trf('fin_collect_from', {'name': r.counterparty}), child: _CollectForm(item: r)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(r.counterparty, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                          Text(r.isClosed ? tr('fin_collected') : tr('fin_receivable'), style: TextStyle(color: r.isClosed ? c.income : c.muted, fontWeight: FontWeight.w700)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(trf('fin_lent_on', {'amount': money(r.principal), 'date': dayLabel(r.lentOn)}), style: TextStyle(color: c.muted, fontSize: 12)),
                      const SizedBox(height: 10),
                      AmountText(trf('fin_remaining', {'amount': money(r.remaining)}), tone: AmountTone.income),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AccountPicker extends ConsumerWidget {
  const _AccountPicker({required this.value, required this.onChanged, this.label});

  final String? value;
  final ValueChanged<String?> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider);
    return accounts.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => Text(tr('fin_load_accounts_err')),
      data: (list) => DropdownButtonFormField<String>(
        isExpanded: true,
        isDense: false,
        itemHeight: null,
        initialValue: value,
        decoration: InputDecoration(label: MonovaFieldLabel(label ?? tr('fin_account'))),
        menuMaxHeight: 260,
        items: [for (final a in list.where((a) => a.isActive)) DropdownMenuItem(value: a.id, child: Text('${a.name} · ${money(a.currentBalance)}'))],
        onChanged: onChanged,
        validator: (v) => v == null ? tr('fin_choose_account') : null,
      ),
    );
  }
}

class _DebtForm extends ConsumerStatefulWidget {
  const _DebtForm();

  @override
  ConsumerState<_DebtForm> createState() => _DebtFormState();
}

class _DebtFormState extends ConsumerState<_DebtForm> {
  final _formKey = GlobalKey<FormState>();
  final _who = TextEditingController();
  final _amount = TextEditingController();
  final _rate = TextEditingController(text: '0');
  String? _accountId;
  DateTime _on = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_who, _amount, _rate]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      await ref.read(repositoryProvider).addDebt(
            counterparty: _who.text.trim(),
            principal: parseAmount(_amount.text)!,
            annualRate: double.tryParse(_rate.text) ?? 0,
            borrowedOn: _on,
            accountId: _accountId!,
          );
      ref.invalidate(debtsProvider);
      ref.invalidate(accountsProvider);
      ref.invalidate(dashboardProvider);
    }, success: tr('fin_borrowing_recorded'));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok && context.mounted) { Navigator.of(context).maybePop(); }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(controller: _who, decoration: InputDecoration(labelText: tr('fin_borrowed_from')), validator: (v) => (v == null || v.trim().isEmpty) ? tr('fin_required') : null),
          const SizedBox(height: 12),
          TextFormField(controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('fin_amount'), prefixText: '₹ '), validator: validateAmount),
          const SizedBox(height: 12),
          TextFormField(controller: _rate, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(label: MonovaFieldLabel(tr('fin_annual_interest0')))),
          const SizedBox(height: 12),
          _AccountPicker(value: _accountId, onChanged: (v) => setState(() => _accountId = v), label: tr('fin_money_arrived_in')),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await pickDate(context: context, initialDate: _on, firstDate: DateTime(2000), lastDate: DateTime.now());
              if (picked != null) setState(() => _on = picked);
            },
            icon: const Icon(Icons.calendar_today_rounded, size: 18),
            label: Text(trf('fin_borrowed_on', {'date': dayLabel(_on)})),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _saving ? null : _save, child: Text(tr('common_save'))),
        ],
      ),
    );
  }
}

class _RepayForm extends ConsumerStatefulWidget {
  const _RepayForm({required this.debt});

  final DebtItem debt;

  @override
  ConsumerState<_RepayForm> createState() => _RepayFormState();
}

class _RepayFormState extends ConsumerState<_RepayForm> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  String? _accountId;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false) || _accountId == null) return;
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      await ref.read(repositoryProvider).repayDebt(widget.debt.id, amount: parseAmount(_amount.text)!, accountId: _accountId!);
      ref.invalidate(debtsProvider);
      ref.invalidate(accountsProvider);
      ref.invalidate(dashboardProvider);
    }, success: tr('fin_repayment_recorded'));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok && context.mounted) { Navigator.of(context).maybePop(); }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(trf('fin_outstanding_interest_first', {'amount': money(widget.debt.totalOutstanding)}), style: TextStyle(color: context.monova.muted)),
          const SizedBox(height: 16),
          _AccountPicker(value: _accountId, onChanged: (v) => setState(() => _accountId = v), label: tr('fin_pay_from')),
          const SizedBox(height: 12),
          TextFormField(controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('fin_repayment'), prefixText: '₹ '), validator: validateAmount),
          const SizedBox(height: 20),
          FilledButton(onPressed: _saving ? null : _save, child: Text(tr('fin_record_repayment'))),
        ],
      ),
    );
  }
}

class _ReceivableForm extends ConsumerStatefulWidget {
  const _ReceivableForm();

  @override
  ConsumerState<_ReceivableForm> createState() => _ReceivableFormState();
}

class _ReceivableFormState extends ConsumerState<_ReceivableForm> {
  final _formKey = GlobalKey<FormState>();
  final _who = TextEditingController();
  final _amount = TextEditingController();
  String? _accountId;
  DateTime _on = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _who.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      await ref.read(repositoryProvider).addReceivable(
            counterparty: _who.text.trim(),
            principal: parseAmount(_amount.text)!,
            lentOn: _on,
            accountId: _accountId!,
          );
      ref.invalidate(receivablesProvider);
      ref.invalidate(accountsProvider);
      ref.invalidate(dashboardProvider);
    }, success: tr('fin_lending_recorded'));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok && context.mounted) { Navigator.of(context).maybePop(); }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(controller: _who, decoration: InputDecoration(labelText: tr('fin_lent_to')), validator: (v) => (v == null || v.trim().isEmpty) ? tr('fin_required') : null),
          const SizedBox(height: 12),
          TextFormField(controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('fin_amount'), prefixText: '₹ '), validator: validateAmount),
          const SizedBox(height: 12),
          _AccountPicker(value: _accountId, onChanged: (v) => setState(() => _accountId = v), label: tr('fin_money_left_from')),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await pickDate(context: context, initialDate: _on, firstDate: DateTime(2000), lastDate: DateTime.now());
              if (picked != null) setState(() => _on = picked);
            },
            icon: const Icon(Icons.calendar_today_rounded, size: 18),
            label: Text(trf('fin_lent_on_label', {'date': dayLabel(_on)})),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _saving ? null : _save, child: Text(tr('common_save'))),
        ],
      ),
    );
  }
}

class _CollectForm extends ConsumerStatefulWidget {
  const _CollectForm({required this.item});

  final ReceivableItem item;

  @override
  ConsumerState<_CollectForm> createState() => _CollectFormState();
}

class _CollectFormState extends ConsumerState<_CollectForm> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  String? _accountId;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false) || _accountId == null) return;
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      await ref.read(repositoryProvider).collect(widget.item.id, amount: parseAmount(_amount.text)!, accountId: _accountId!);
      ref.invalidate(receivablesProvider);
      ref.invalidate(accountsProvider);
      ref.invalidate(dashboardProvider);
    }, success: tr('fin_collection_recorded'));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok && context.mounted) { Navigator.of(context).maybePop(); }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(trf('fin_still_to_collect', {'amount': money(widget.item.remaining)}), style: TextStyle(color: context.monova.muted)),
          const SizedBox(height: 16),
          _AccountPicker(value: _accountId, onChanged: (v) => setState(() => _accountId = v), label: tr('fin_money_arrives_in')),
          const SizedBox(height: 12),
          TextFormField(controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('fin_amount_received'), prefixText: '₹ '), validator: validateAmount),
          const SizedBox(height: 20),
          FilledButton(onPressed: _saving ? null : _save, child: Text(tr('fin_record_collection'))),
        ],
      ),
    );
  }
}

/// Loans and EMIs: outstanding principal, schedule, and paying the next installment in order.
class LoansScreen extends ConsumerWidget {
  const LoansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loans = ref.watch(loansProvider);
    final c = context.monova;
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('nav_loans'))),
      bottomNavigationBar: PageActionBar(
        backgroundColor: c.accentStart,
        foregroundColor: c.onAccent,
        onPressed: () => FormSheet.show<void>(context, title: tr('fin_new_loan'), child: const _LoanForm()),
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('fin_loan')),
      ),
      body: loans.when(
        loading: () => const LoadingBox(),
        error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(loansProvider)),
        data: (list) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            if (list.isEmpty)
              EmptyState(icon: Icons.directions_car_rounded, title: tr('fin_no_loans'), message: tr('fin_no_loans_msg')),
            for (final loan in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: MonovaCard(
                  onTap: () => showModalBottomSheet<void>(
                    useRootNavigator: true,
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => _LoanDetailSheet(loanId: loan.id),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(loan.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                          Text(loan.isClosed ? tr('fin_closed') : tr('fin_active'), style: TextStyle(color: loan.isClosed ? c.income : c.warning, fontWeight: FontWeight.w700)),
                        ],
                      ),
                      Text(loan.lender, style: TextStyle(color: c.muted, fontSize: 12)),
                      const SizedBox(height: 10),
                      ProgressBar(value: loan.termMonths == 0 ? 0 : loan.paidInstallments / loan.termMonths * 100, color: c.accentStart),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: Text(trf('fin_emi_paid', {'emi': money(loan.emiAmount), 'paid': loan.paidInstallments, 'term': loan.termMonths}), style: TextStyle(color: c.muted, fontSize: 12))),
                          AmountText(trf('fin_outstanding', {'amount': money(loan.outstanding)}), tone: AmountTone.expense, size: 13),
                        ],
                      ),
                      if (loan.nextDueOn != null) ...[
                        const SizedBox(height: 6),
                        Text(trf('fin_next_emi', {'amount': money(loan.nextAmount ?? 0), 'date': dayLabel(loan.nextDueOn!)}), style: TextStyle(color: c.warning, fontSize: 12, fontWeight: FontWeight.w600)),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LoanDetailSheet extends ConsumerStatefulWidget {
  const _LoanDetailSheet({required this.loanId});

  final String loanId;

  @override
  ConsumerState<_LoanDetailSheet> createState() => _LoanDetailSheetState();
}

class _LoanDetailSheetState extends ConsumerState<_LoanDetailSheet> {
  String? _accountId;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final loans = ref.watch(loansProvider);
    final c = context.monova;
    return loans.maybeWhen(
      data: (list) {
        final matches = list.where((l) => l.id == widget.loanId);
        if (matches.isEmpty) return const SizedBox.shrink();
        final loan = matches.first;
        final next = loan.schedule.where((i) => !i.isPaid).isEmpty ? null : loan.schedule.firstWhere((i) => !i.isPaid);
        return Container(
          decoration: BoxDecoration(color: c.raised, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 12),
              Text(loan.name, style: Theme.of(context).textTheme.titleLarge),
              Text(trf('fin_principal_rate_months', {'principal': money(loan.principal), 'rate': loan.annualRate.toStringAsFixed(2), 'months': loan.termMonths}), style: TextStyle(color: c.muted)),
              const SizedBox(height: 8),
              Text(trf('fin_total_interest', {'amount': money(loan.totalInterest)}), style: TextStyle(color: c.muted)),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final i in loan.schedule)
                      ListTile(
                        dense: true,
                        leading: Icon(i.isPaid ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: i.isPaid ? c.income : c.muted),
                        title: Text(trf('fin_emi_n_date', {'number': i.number, 'date': dayLabel(i.dueOn)})),
                        subtitle: Text(trf('fin_principal_interest', {'principal': money(i.principalComponent), 'interest': money(i.interestComponent)}), style: TextStyle(color: c.muted, fontSize: 12)),
                        trailing: AmountText(money(i.amount), size: 13),
                      ),
                  ],
                ),
              ),
              if (next != null) ...[
                const SizedBox(height: 8),
                _AccountPicker(value: _accountId, onChanged: (v) => setState(() => _accountId = v), label: tr('fin_pay_emi_from')),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: _busy || _accountId == null
                      ? null
                      : () async {
                          setState(() => _busy = true);
                          final ok = await runAction(context, () async {
                            await ref.read(repositoryProvider).payInstallment(loan.id, next.number, accountId: _accountId!);
                            ref.invalidate(loansProvider);
                            ref.invalidate(accountsProvider);
                            ref.invalidate(dashboardProvider);
                          }, success: trf('fin_emi_n_paid', {'number': next.number}));
                          if (!mounted) return;
                          setState(() => _busy = false);
                          if (ok && context.mounted) { Navigator.of(context).maybePop(); }
                        },
                  child: Text(trf('fin_pay_emi_n', {'number': next.number, 'amount': money(next.amount)})),
                ),
              ],
            ],
          ),
        );
      },
      orElse: () => const LoadingBox(),
    );
  }
}

class _LoanForm extends ConsumerStatefulWidget {
  const _LoanForm();

  @override
  ConsumerState<_LoanForm> createState() => _LoanFormState();
}

class _LoanFormState extends ConsumerState<_LoanForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _lender = TextEditingController();
  final _principal = TextEditingController();
  final _rate = TextEditingController();
  final _term = TextEditingController(text: '12');
  String? _accountId;
  DateTime _start = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _lender, _principal, _rate, _term]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      await ref.read(repositoryProvider).addLoan(
            name: _name.text.trim(),
            lender: _lender.text.trim(),
            principal: parseAmount(_principal.text)!,
            annualRate: double.parse(_rate.text),
            termMonths: int.parse(_term.text),
            startOn: _start,
            accountId: _accountId!,
          );
      ref.invalidate(loansProvider);
      ref.invalidate(accountsProvider);
      ref.invalidate(dashboardProvider);
    }, success: tr('fin_loan_added'));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok && context.mounted) { Navigator.of(context).maybePop(); }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(controller: _name, decoration: InputDecoration(labelText: tr('fin_loan_name_hint')), validator: (v) => (v == null || v.trim().isEmpty) ? tr('fin_required') : null),
          const SizedBox(height: 12),
          TextFormField(controller: _lender, decoration: InputDecoration(labelText: tr('fin_lender')), validator: (v) => (v == null || v.trim().isEmpty) ? tr('fin_required') : null),
          const SizedBox(height: 12),
          TextFormField(controller: _principal, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('fin_principal'), prefixText: '₹ '), validator: validateAmount),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _rate,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters,
                  decoration: InputDecoration(labelText: tr('fin_interest_year')),
                  validator: (v) {
                    final r = double.tryParse(v ?? '');
                    return (r == null || r < 0 || r > 100) ? '0–100' : null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _term,
                  keyboardType: TextInputType.number, inputFormatters: wholeNumberFormatters,
                  decoration: InputDecoration(labelText: tr('fin_months')),
                  validator: (v) {
                    final t = int.tryParse(v ?? '');
                    return (t == null || t < 1 || t > 600) ? '1–600' : null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _AccountPicker(value: _accountId, onChanged: (v) => setState(() => _accountId = v), label: tr('fin_proceeds_in')),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await pickDate(context: context, initialDate: _start, firstDate: DateTime(2000), lastDate: DateTime.now());
              if (picked != null) setState(() => _start = picked);
            },
            icon: const Icon(Icons.calendar_today_rounded, size: 18),
            label: Text(trf('fin_started_on', {'date': dayLabel(_start)})),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _saving ? null : _save, child: Text(tr('fin_create_loan'))),
        ],
      ),
    );
  }
}
