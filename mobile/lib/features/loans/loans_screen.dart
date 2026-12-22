import 'package:monova_app/core/input_rules.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/loans.dart';
import '../../core/rate_input.dart';
import '../../core/rate_units.dart';
import '../../core/reminders.dart' show addMonths;
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../shared/date_inputs.dart';

int _cents(String text) {
  final v = double.tryParse(text.replaceAll(',', '').trim());
  if (v == null || !v.isFinite || v < 0) return 0;
  return (v * 100).round();
}

String _id() => DateTime.now().microsecondsSinceEpoch.toString();

/// Loans you are repaying and money you borrowed, with repayments tracked on this phone.
class LoanTrackerScreen extends StatefulWidget {
  const LoanTrackerScreen({super.key});

  @override
  State<LoanTrackerScreen> createState() => _LoanTrackerScreenState();
}

class _LoanTrackerScreenState extends State<LoanTrackerScreen> {
  List<Loan> _loans = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final loans = await LoanStore.load();
    if (mounted)
      setState(() {
        _loans = loans;
        _loaded = true;
      });
  }

  Future<void> _add() async {
    final loan = await FormSheet.show<Loan>(
      context,
      title: tr('fin_loans_add_title'),
      child: const _LoanForm(),
    );
    if (loan == null) return;
    final next = [..._loans, loan];
    setState(() => _loans = next);
    await LoanStore.save(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final today = DateTime.now();
    final open = [
      for (final l in _loans)
        if (!l.finished) l,
    ];
    final done = [
      for (final l in _loans)
        if (l.finished) l,
    ];
    final owed = open.fold<int>(0, (s, l) => s + l.outstandingCents());
    final overdue = open.fold<int>(
      0,
      (s, l) => s + l.overdueInstallments(today),
    );
    final monthly = open.fold<int>(0, (s, l) => s + l.emiCents);
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('money_loans'))),
      floatingActionButton: _loaded && _loans.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: _add,
              icon: const Icon(Icons.add_rounded),
              label: Text(tr('fin_loans_add')),
            )
          : null,
      body: !_loaded
          ? const LoadingBox()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                if (_loans.isNotEmpty) ...[
                  MonovaCard(
                    gradient: c.hero,
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Expanded(
                          child: _Figure(
                            label: tr('fin_loans_still_repay'),
                            value: money(owed / 100),
                            onHero: true,
                          ),
                        ),
                        Expanded(
                          child: _Figure(
                            label: tr('fin_loans_each_month'),
                            value: money(monthly / 100),
                            onHero: true,
                          ),
                        ),
                        Expanded(
                          child: _Figure(
                            label: tr('fin_loans_overdue_count'),
                            value: '$overdue',
                            onHero: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (_loans.isEmpty)
                  EmptyState(
                    icon: Icons.account_balance_outlined,
                    title: tr('fin_loans_none_title'),
                    message: tr('fin_loans_none_msg'),
                    actionLabel: tr('fin_loans_add_first'),
                    onAction: _add,
                  ),
                if (open.isNotEmpty) ...[
                  SectionTitle(tr('fin_open')),
                  const SizedBox(height: 8),
                  for (final l in open)
                    _LoanCard(
                      loan: l,
                      today: today,
                      onTap: () => _openDetail(l),
                    ),
                ],
                if (done.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SectionTitle(tr('fin_loans_finished')),
                  const SizedBox(height: 8),
                  for (final l in done)
                    _LoanCard(
                      loan: l,
                      today: today,
                      onTap: () => _openDetail(l),
                    ),
                ],
              ],
            ),
    );
  }

  Future<void> _openDetail(Loan l) async {
    await context.push('/loans/${l.id}');
    await _load();
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    this.onHero = false,
  });

  final String label;
  final String value;
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final fg = onHero ? c.onAccent : c.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            color: fg,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: onHero ? c.onAccent.withValues(alpha: 0.9) : c.muted,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

class _LoanCard extends StatelessWidget {
  const _LoanCard({
    required this.loan,
    required this.today,
    required this.onTap,
  });

  final Loan loan;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final overdueCount = loan.overdueInstallments(today);
    final next = loan.nextDueDate();
    final status = loan.finished
        ? tr('fin_loans_fully_repaid')
        : overdueCount > 0
        ? trf('fin_loans_n_overdue', {'count': overdueCount})
        : next != null
        ? trf('fin_loans_next_inst', {'date': dayLabel(next)})
        : tr('fin_loans_repay_any');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MonovaCard(
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    loan.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: c.accentStart.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    loan.isEmi ? tr('fin_loan') : tr('fin_loans_borrowed'),
                    style: TextStyle(
                      color: c.accentStart,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              trf('fin_loans_left_of', {
                'left': money(loan.outstandingCents() / 100),
                'total': money(loan.principalCents / 100),
              }),
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
            const SizedBox(height: 8),
            ProgressBar(
              value: loan.progress,
              color: loan.finished ? c.income : c.accentStart,
            ),
            const SizedBox(height: 6),
            Text(
              status,
              style: TextStyle(
                color: overdueCount > 0 ? c.expense : c.muted,
                fontSize: 12,
                fontWeight: overdueCount > 0
                    ? FontWeight.w700
                    : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One loan: the summary, its instalment schedule (for loans), the repayments, and record, edit and delete.
class LoanDetailScreen extends StatefulWidget {
  const LoanDetailScreen({super.key, required this.id});

  final String id;

  @override
  State<LoanDetailScreen> createState() => _LoanDetailScreenState();
}

class _LoanDetailScreenState extends State<LoanDetailScreen> {
  Loan? _loan;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await LoanStore.load();
    final matches = all.where((l) => l.id == widget.id).toList();
    if (mounted)
      setState(() {
        _loan = matches.isEmpty ? null : matches.first;
        _loaded = true;
      });
  }

  Future<void> _save(Loan updated) async {
    setState(() => _loan = updated);
    final all = await LoanStore.load();
    await LoanStore.save([
      for (final l in all) l.id == updated.id ? updated : l,
    ]);
  }

  Future<void> _recordPayment() async {
    final loan = _loan;
    if (loan == null) return;
    final p = await FormSheet.show<LoanPayment>(
      context,
      title: loan.isEmi
          ? tr('fin_loans_record_inst')
          : tr('fin_loans_record_rep'),
      child: _PaymentForm(
        defaultCents: loan.isEmi ? loan.nextPaymentCents : 0,
        outstandingCents: loan.outstandingCents(),
      ),
    );
    if (p == null) return;
    await _save(loan.withPayment(p));
  }

  Future<void> _edit() async {
    final loan = _loan;
    if (loan == null) return;
    final updated = await FormSheet.show<Loan>(
      context,
      title: tr('fin_loans_edit'),
      child: _LoanForm(initial: loan),
    );
    if (updated == null) return;
    await _save(updated);
  }

  Future<void> _deletePayment(LoanPayment p) async {
    final loan = _loan;
    if (loan == null) return;
    if (!await confirmAction(context, title: tr('del_payment_q'), body: tr('plans_delete_body'), action: tr('common_delete'))) return;
    await _save(loan.withoutPayment(p.id));
  }

  Future<void> _delete() async {
    final loan = _loan;
    if (loan == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trf('fin_loans_delete_q', {'name': loan.name})),
        content: Text(tr('fin_loans_delete_msg')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('common_cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.monova.expense,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('common_delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final all = await LoanStore.load();
    await LoanStore.save([
      for (final l in all)
        if (l.id != loan.id) l,
    ]);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final loan = _loan;
    if (!_loaded) return const Scaffold(body: LoadingBox());
    if (loan == null) {
      return Scaffold(
        appBar: AppBar(title: MonovaPageTitle(tr('fin_loan'))),
        body: EmptyState(
          icon: Icons.error_outline_rounded,
          title: tr('fin_loans_not_found'),
          message: tr('fin_loans_maybe_deleted'),
        ),
      );
    }
    final today = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(loan.name),
        actions: [
          IconButton(
            tooltip: tr('fin_loans_edit_tip'),
            icon: const Icon(Icons.edit_outlined),
            onPressed: _edit,
          ),
          IconButton(
            tooltip: tr('common_delete'),
            icon: Icon(Icons.delete_outline_rounded, color: c.expense),
            onPressed: _delete,
          ),
        ],
      ),
      floatingActionButton: loan.finished
          ? null
          : FloatingActionButton.extended(
              onPressed: _recordPayment,
              icon: const Icon(Icons.payments_rounded),
              label: Text(
                loan.isEmi
                    ? tr('fin_loans_record_inst_btn')
                    : tr('fin_record_repayment'),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          MonovaCard(
            gradient: c.hero,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trf(
                    loan.isEmi
                        ? 'fin_loans_loan_from'
                        : 'fin_loans_borrowed_from',
                    {'name': loan.name},
                  ),
                  style: TextStyle(
                    color: c.onAccent.withValues(alpha: 0.9),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  money(loan.outstandingCents() / 100),
                  style: TextStyle(
                    color: c.onAccent,
                    fontWeight: FontWeight.w800,
                    fontSize: 28,
                  ),
                ),
                Text(
                  tr('fin_loans_still_repay_lc'),
                  style: TextStyle(
                    color: c.onAccent.withValues(alpha: 0.9),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                ProgressBar(value: loan.progress, color: c.onAccent),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 18,
                  runSpacing: 10,
                  children: [
                    _Figure(
                      label: tr('fin_loans_borrowed'),
                      value: money(loan.principalCents / 100),
                      onHero: true,
                    ),
                    _Figure(
                      label: tr('fin_loans_repaid_so_far'),
                      value: money(loan.paidCents / 100),
                      onHero: true,
                    ),
                    if (loan.isEmi)
                      _Figure(
                        label: tr('fin_loans_instalment'),
                        value: money(loan.emiCents / 100),
                        onHero: true,
                      ),
                    if (loan.isEmi)
                      _Figure(
                        label: tr('fin_loans_interest_a_year'),
                        value: '${loan.annualRatePercent.toStringAsFixed(2)}%',
                        onHero: true,
                      ),
                    if (loan.isEmi)
                      _Figure(
                        label: tr('fin_months'),
                        value: '${loan.months}',
                        onHero: true,
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (loan.overdueInstallments(today) > 0) ...[
            const SizedBox(height: 12),
            MonovaCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: c.expense),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      trf('fin_loans_overdue_warn', {
                        'count': loan.overdueInstallments(today),
                      }),
                      style: TextStyle(
                        color: c.expense,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (loan.isEmi) ...[
            const SizedBox(height: 18),
            SectionTitle(tr('fin_loans_instalments')),
            const SizedBox(height: 8),
            for (var k = 1; k <= loan.months; k++)
              _InstalmentRow(
                number: k,
                due: addMonths(loan.startDate, k),
                cents: loan.installmentCents(k),
                paid: k <= loan.paidInstallments,
                overdue:
                    k > loan.paidInstallments &&
                    !addMonths(
                      loan.startDate,
                      k,
                    ).isAfter(DateTime(today.year, today.month, today.day)),
              ),
          ],
          const SizedBox(height: 18),
          SectionTitle(tr('fin_loans_repayments')),
          const SizedBox(height: 8),
          if (loan.payments.isEmpty)
            MonovaCard(
              child: Text(
                tr('fin_loans_nothing_repaid'),
                style: TextStyle(color: c.muted),
              ),
            )
          else
            for (final p in loan.payments.reversed) ...[
              MonovaCard(
                padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            money(p.cents / 100),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${dayLabel(p.date)}${p.note.isEmpty ? '' : ' · ${p.note}'}',
                            style: TextStyle(color: c.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: tr('fin_loans_delete_repayment'),
                      icon: Icon(Icons.delete_outline_rounded, color: c.muted),
                      onPressed: () => _deletePayment(p),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _InstalmentRow extends StatelessWidget {
  const _InstalmentRow({
    required this.number,
    required this.due,
    required this.cents,
    required this.paid,
    required this.overdue,
  });

  final int number;
  final DateTime due;
  final int cents;
  final bool paid;
  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final color = paid ? c.income : (overdue ? c.expense : c.muted);
    final label = paid
        ? tr('fin_loans_paid')
        : (overdue ? tr('fin_loans_overdue') : tr('fin_loans_due'));
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '$number',
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              dayLabel(due),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Text(money(cents / 100)),
          const SizedBox(width: 12),
          SizedBox(
            width: 70,
            child: Text(
              label,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A loan or borrowing: loans take principal, rate and months; borrowed money takes only the amount.
class _LoanForm extends StatefulWidget {
  const _LoanForm({this.initial});

  final Loan? initial;

  @override
  State<_LoanForm> createState() => _LoanFormState();
}

class _LoanFormState extends State<_LoanForm> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _principal = TextEditingController(
    text: widget.initial == null
        ? ''
        : (widget.initial!.principalCents / 100).toStringAsFixed(0),
  );
  late final _rate = TextEditingController(
    text: widget.initial == null ? '' : '${widget.initial!.annualRatePercent}',
  );
  RateUnit _unit = RateUnit.percentYear;
  late final _months = TextEditingController(
    text: widget.initial == null || widget.initial!.months == 0
        ? ''
        : '${widget.initial!.months}',
  );
  late final _notes = TextEditingController(text: widget.initial?.notes ?? '');
  late String _kind = widget.initial?.kind ?? 'open';
  late bool _useInterest = (widget.initial?.annualRatePercent ?? 0) > 0;
  late DateTime _start = widget.initial?.startDate ?? DateTime.now();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _principal.dispose();
    _rate.dispose();
    _months.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final principal = _cents(_principal.text);
    final typedRate = double.tryParse(_rate.text.trim());
    final rate = _useInterest
        ? toAnnualPercent(typedRate ?? double.nan, _unit)
        : 0.0;
    final months = int.tryParse(_months.text.trim()) ?? 0;
    if (name.isEmpty) {
      setState(
        () => _error = _kind == 'emi'
            ? tr('fin_loans_err_lender')
            : tr('fin_loans_err_from'),
      );
      return;
    }
    if (principal <= 0) {
      setState(() => _error = tr('fin_loans_err_amount'));
      return;
    }
    if (_kind == 'emi' && (months < 1 || months > 360)) {
      setState(() => _error = tr('fin_loans_err_months'));
      return;
    }
    if (_kind == 'emi' &&
        (!rate.isFinite ||
            rate < 0 ||
            rate > 60 ||
            (_useInterest && rate == 0))) {
      setState(() => _error = tr('fin_loans_err_rate'));
      return;
    }
    final base = widget.initial;
    final loan = Loan(
      id: base?.id ?? _id(),
      name: name,
      kind: _kind,
      principalCents: principal,
      startDate: DateTime(_start.year, _start.month, _start.day),
      annualRatePercent: _kind == 'emi' ? rate : 0,
      months: _kind == 'emi' ? months : 0,
      payments: base?.payments ?? const [],
      notes: _notes.text.trim(),
    );
    Navigator.of(context).pop(loan);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final isEmi = _kind == 'emi';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'emi', label: Text(tr('fin_loans_kind_emi'))),
            ButtonSegment(value: 'open', label: Text(tr('fin_loans_borrowed'))),
          ],
          selected: {_kind},
          onSelectionChanged: (s) => setState(() => _kind = s.first),
        ),
        const SizedBox(height: 6),
        Text(
          isEmi ? tr('fin_loans_hint_emi') : tr('fin_loans_hint_open'),
          style: TextStyle(color: c.muted, fontSize: 12),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _name,
          autofocus: widget.initial == null,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: isEmi
                ? tr('fin_loans_lender_req')
                : tr('fin_loans_borrowed_from_req'),
          ),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _principal,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: amountFormatters,
          decoration: InputDecoration(
            labelText: isEmi
                ? tr('fin_loans_loan_amount_req')
                : tr('fin_loans_amount_borrowed_req'),
            prefixText: '₹ ',
          ),
        ),
        if (isEmi) ...[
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
          if (_useInterest)
            RateInput(
              controller: _rate,
              unit: _unit,
              onUnitChanged: (u) => setState(() => _unit = u),
              onChanged: () => setState(() {}),
            ),
          const SizedBox(height: 12),
          TextField(onChanged: (_) => _clearError(), 
            controller: _months,
            keyboardType: TextInputType.number,
            inputFormatters: wholeNumberFormatters,
            decoration: InputDecoration(labelText: tr('fin_loans_months_req')),
          ),
        ],
        const SizedBox(height: 12),
        DateSelector(
          label: isEmi ? tr('fin_loans_started') : tr('fin_loans_borrowed_on'),
          value: _start,
          firstYear: DateTime.now().year - 30,
          lastYear: DateTime.now().year + 1,
          onChanged: (d) => setState(() => _start = d),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _notes,
          decoration: InputDecoration(labelText: tr('fin_loans_note_opt')),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _save,
          child: Text(
            widget.initial == null
                ? tr('common_save')
                : tr('fin_loans_save_changes'),
          ),
        ),
      ],
    );
  }
}

class _PaymentForm extends StatefulWidget {
  const _PaymentForm({required this.defaultCents, required this.outstandingCents});

  final int defaultCents;

  /// What is still owed. A repayment cannot be more than this.
  final int outstandingCents;

  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  late final _amount = TextEditingController(
    text: widget.defaultCents > 0
        ? (widget.defaultCents / 100).toStringAsFixed(2)
        : '',
  );
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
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
    final cents = _cents(_amount.text);
    if (cents <= 0) {
      setState(() => _error = tr('fin_loans_err_paid'));
      return;
    }
    if (cents > widget.outstandingCents) {
      setState(() => _error = tr('fin_loans_err_over'));
      return;
    }
    Navigator.of(context).pop(
      LoanPayment(
        id: _id(),
        date: DateTime(_date.year, _date.month, _date.day),
        cents: cents,
        note: _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), 
          controller: _amount,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: amountFormatters,
          decoration: InputDecoration(
            labelText: tr('fin_loans_amount_paid'),
            prefixText: '₹ ',
          ),
        ),
        const SizedBox(height: 12),
        DateSelector(
          label: tr('fin_loans_paid_on'),
          value: _date,
          firstYear: DateTime.now().year - 30,
          lastYear: DateTime.now().year + 1,
          onChanged: (d) => setState(() => _date = d),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _note,
          decoration: InputDecoration(labelText: tr('fin_loans_note_opt')),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(tr('common_save'))),
      ],
    );
  }
}
