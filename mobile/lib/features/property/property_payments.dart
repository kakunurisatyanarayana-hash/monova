import 'package:monova_app/core/input_rules.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/property_money.dart';
import '../../core/property_store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../shared/date_inputs.dart';
import '../../core/i18n.dart';
import '../../core/i18n_property.dart';

int _cents(String text) {
  final v = double.tryParse(text.replaceAll(',', '').trim());
  if (v == null || !v.isFinite || v <= 0) return 0;
  return (v * 100).round();
}

String kindLabel(String kind) => switch (kind) {
  'rent' => tr('prop_pay_rent_received'),
  'advance' => tr('prop_pay_advance_received'),
  'deposit' => tr('prop_pay_deposit_received'),
  'refund' => tr('prop_pay_deposit_refunded'),
  _ => tr('prop_pay_expense'),
};

/// The payment form, for a new payment or to edit one. A property-level form (no guest) also records expenses.
class PaymentForm extends StatefulWidget {
  const PaymentForm({
    super.key,
    required this.propertyId,
    this.personId = '',
    this.roomId = '',
    this.tenancyId = '',
    this.expenseOnly = false,
    this.tenants = const [],
    this.initial,
  });

  final String propertyId;
  final String personId;
  final String roomId;
  final String tenancyId;
  final bool expenseOnly;

  /// Active stays with rent in this property. Used by a property-level rent payment to pick whose rent it is.
  final List<Tenancy> tenants;

  /// The payment being edited. Its id, guest and stay are kept.
  final Payment? initial;

  @override
  State<PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<PaymentForm> {
  late final _amount = TextEditingController(
    text: widget.initial == null
        ? ''
        : (widget.initial!.amountCents / 100).toStringAsFixed(2),
  );
  late final _period = TextEditingController(
    text: widget.initial?.periodLabel ?? '',
  );
  late final _reference = TextEditingController(
    text: widget.initial?.reference ?? '',
  );
  late final _note = TextEditingController(text: widget.initial?.note ?? '');
  late String _kind =
      widget.initial?.kind ?? (widget.expenseOnly ? 'expense' : 'rent');
  late String _method = widget.initial?.method ?? paymentMethods.first;
  late String _category = widget.initial?.category.isNotEmpty == true
      ? widget.initial!.category
      : expenseCategories.first;
  late DateTime _date = widget.initial?.date ?? dayOnly(DateTime.now());
  late Tenancy? _tenant = widget.tenants.length == 1 ? widget.tenants.first : null;
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  /// Expenses are offered only at property level, not on a guest's page.
  bool get _canRecordExpense => widget.personId.isEmpty;

  @override
  void dispose() {
    _amount.dispose();
    _period.dispose();
    _reference.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final cents = _cents(_amount.text);
    if (cents <= 0) {
      setState(() => _error = tr('prop_pay_enter_amount'));
      return;
    }
    // A new rent payment at property level must say whose rent it is, so it counts against that tenant's dues.
    final needsTenant = widget.initial == null &&
        _kind == 'rent' &&
        widget.tenants.length > 1 &&
        _tenant == null;
    if (needsTenant) {
      setState(() => _error = tr('prop_pay_pick_tenant'));
      return;
    }
    final base = widget.initial;
    final stay = base == null && _kind == 'rent' ? _tenant : null;
    Navigator.of(context).pop(
      Payment(
        id: base?.id ?? PropertyStore.newId(),
        propertyId: base?.propertyId ?? widget.propertyId,
        kind: _kind,
        amountCents: cents,
        date: _date,
        roomId: base?.roomId ?? stay?.roomId ?? widget.roomId,
        tenancyId: base?.tenancyId ?? stay?.id ?? widget.tenancyId,
        personId: base?.personId ?? stay?.personId ?? widget.personId,
        method: _method,
        periodLabel: _kind == 'rent' || _kind == 'advance'
            ? _period.text.trim()
            : '',
        reference: _reference.text.trim(),
        note: _note.text.trim(),
        category: _kind == 'expense' ? _category : '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isExpense = _kind == 'expense';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          isExpanded: true,
          itemHeight: null,
          initialValue: _kind,
          decoration: InputDecoration(labelText: tr('prop_pay_what_for')),
          items: [
            if (!widget.expenseOnly)
              DropdownMenuItem(
                value: 'rent',
                child: Text(tr('prop_pay_rent_received')),
              ),
            if (!widget.expenseOnly)
              DropdownMenuItem(
                value: 'advance',
                child: Text(tr('prop_pay_advance_received')),
              ),
            if (!widget.expenseOnly)
              DropdownMenuItem(
                value: 'deposit',
                child: Text(tr('prop_pay_deposit_sep')),
              ),
            if (!widget.expenseOnly)
              DropdownMenuItem(
                value: 'refund',
                child: Text(tr('prop_pay_deposit_refunded')),
              ),
            if (_canRecordExpense || isExpense)
              DropdownMenuItem(
                value: 'expense',
                child: Text(tr('prop_pay_expense_long')),
              ),
          ],
          onChanged: (v) => setState(() => _kind = v ?? _kind),
        ),
        const SizedBox(height: 12),
        if (widget.initial == null && _kind == 'rent' && widget.tenants.length > 1) ...[
          DropdownButtonFormField<Tenancy>(
            isExpanded: true,
            isDense: false,
            itemHeight: null,
            initialValue: _tenant,
            decoration: InputDecoration(labelText: tr('prop_pay_rent_from')),
            items: [
              for (final t in widget.tenants)
                DropdownMenuItem(value: t, child: Text(t.name)),
            ],
            onChanged: (v) => setState(() {
              _tenant = v;
              _error = null;
            }),
          ),
          const SizedBox(height: 12),
        ],
        if (isExpense) ...[
          DropdownButtonFormField<String>(
            isExpanded: true,
            itemHeight: null,
            initialValue: _category,
            decoration: InputDecoration(labelText: tr('prop_pay_expense_type')),
            items: [
              for (final cat in expenseCategories)
                DropdownMenuItem(value: cat, child: Text(propLabel(cat))),
            ],
            onChanged: (v) => setState(() => _category = v ?? _category),
          ),
          const SizedBox(height: 12),
        ],
        TextField(onChanged: (_) => _clearError(), 
          controller: _amount,
          autofocus: widget.initial == null,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: amountFormatters,
          decoration: InputDecoration(
            labelText: tr('prop_pay_amount'),
            prefixText: '₹ ',
          ),
        ),
        const SizedBox(height: 12),
        DateSelector(
          label: tr('prop_pay_date'),
          value: _date,
          firstYear: 2020,
          onChanged: (d) => setState(() => _date = d),
        ),
        const SizedBox(height: 12),
        if (_kind == 'rent' || _kind == 'advance') ...[
          TextField(onChanged: (_) => _clearError(), 
            controller: _period,
            decoration: InputDecoration(
              labelText: tr('prop_pay_period'),
              hintText: '${tr('fee_month_${_date.month}')} ${_date.year}',
            ),
          ),
          const SizedBox(height: 12),
        ],
        DropdownButtonFormField<String>(
          isExpanded: true,
          itemHeight: null,
          initialValue: _method,
          decoration: InputDecoration(labelText: tr('prop_pay_how')),
          items: [
            for (final m in paymentMethods)
              DropdownMenuItem(value: m, child: Text(propLabel(m))),
          ],
          onChanged: (v) => setState(() => _method = v ?? _method),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _reference,
          decoration: InputDecoration(
            labelText: tr('prop_pay_ref'),
          ),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _note,
          decoration: InputDecoration(labelText: tr('prop_notes_opt')),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _save,
          child: Text(
            widget.initial == null
                ? (isExpense ? tr('prop_pay_save_expense') : tr('prop_pay_save_payment'))
                : tr('prop_save_changes'),
          ),
        ),
      ],
    );
  }
}

/// Every payment of one scope (a guest, or a property), with totals, and add, edit and delete.
/// Changes go back through [onChanged], which saves them and updates Monova Finance.
class PaymentsSection extends StatelessWidget {
  const PaymentsSection({
    super.key,
    required this.book,
    required this.payments,
    required this.onChanged,
    required this.propertyId,
    this.title = '',
    this.personId = '',
    this.roomId = '',
    this.tenancyId = '',
    this.expenseOnly = false,
  });

  final PropertyBook book;
  final List<Payment> payments;
  final ValueChanged<PropertyBook> onChanged;
  final String propertyId;
  final String title;
  final String personId;
  final String roomId;
  final String tenancyId;
  final bool expenseOnly;

  Future<void> _add(BuildContext context) async {
    final p = await FormSheet.show<Payment>(
      context,
      title: expenseOnly ? tr('prop_pay_add_expense_title') : tr('prop_pay_record_title'),
      child: PaymentForm(
        propertyId: propertyId,
        personId: personId,
        roomId: roomId,
        tenancyId: tenancyId,
        expenseOnly: expenseOnly,
        // Property-level rent is tied to an active tenant, so it counts against their dues.
        tenants: expenseOnly || personId.isNotEmpty
            ? const []
            : [
                for (final t in book.tenancies)
                  if (t.propertyId == propertyId &&
                      t.rentCents > 0 &&
                      t.isActiveOn(dayOnly(DateTime.now())))
                    t,
              ],
      ),
    );
    if (p == null) return;
    onChanged(book.copyWith(payments: [...book.payments, p]));
  }

  Future<void> _edit(BuildContext context, Payment p) async {
    final updated = await FormSheet.show<Payment>(
      context,
      title: trf('prop_pay_edit_kind', {'kind': kindLabel(p.kind).toLowerCase()}),
      child: PaymentForm(
        propertyId: p.propertyId,
        personId: p.personId,
        roomId: p.roomId,
        tenancyId: p.tenancyId,
        expenseOnly: expenseOnly,
        initial: p,
      ),
    );
    if (updated == null) return;
    onChanged(
      book.copyWith(
        payments: [for (final x in book.payments) x.id == p.id ? updated : x],
      ),
    );
  }

  Future<void> _delete(BuildContext context, Payment p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('prop_pay_delete_title')),
        content: Text(
          trf('prop_pay_delete_body', {'kind': kindLabel(p.kind), 'amount': money(p.amountCents / 100)}),
        ),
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
    onChanged(
      book.copyWith(
        payments: [
          for (final x in book.payments)
            if (x.id != p.id) x,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    var income = 0;
    var spent = 0;
    for (final p in payments) {
      if (p.isIncome) income += p.amountCents;
      if (p.isExpense) spent += p.amountCents;
    }
    final shown = [...payments]..sort((a, b) => b.date.compareTo(a.date));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: SectionTitle(title.isEmpty ? tr('prop_pay_title') : title)),
            TextButton.icon(
              onPressed: () => _add(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(expenseOnly ? tr('prop_pay_add_expense') : tr('prop_add')),
            ),
          ],
        ),
        MonovaCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: _Total(
                  label: tr('prop_pay_income'),
                  value: money(income / 100),
                  color: c.income,
                ),
              ),
              Expanded(
                child: _Total(
                  label: tr('prop_pay_expenses'),
                  value: money(spent / 100),
                  color: c.expense,
                ),
              ),
              Expanded(
                child: _Total(
                  label: tr('prop_pay_net'),
                  value: money((income - spent) / 100),
                  color: income >= spent ? c.income : c.expense,
                ),
              ),
              Expanded(
                child: _Total(
                  label: tr('prop_pay_entries'),
                  value: '${payments.length}',
                  color: c.ink,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          MonovaCard(
            child: Text(
              expenseOnly
                  ? tr('prop_pay_none_expense')
                  : tr('prop_pay_none'),
              style: TextStyle(color: c.muted),
            ),
          )
        else
          for (final p in shown.take(40)) ...[
            MonovaCard(
              padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
              onTap: () => _edit(context, p),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${kindLabel(p.kind)}${p.category.isEmpty ? '' : ' · ${propLabel(p.category)}'}${p.periodLabel.isEmpty ? '' : ' · ${p.periodLabel}'}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${dayLabel(p.date)} · ${propLabel(p.method)}${p.reference.isEmpty ? '' : ' · ${tr('prop_pay_ref_short')} ${p.reference}'}${p.note.isEmpty ? '' : ' · ${p.note}'}',
                          style: TextStyle(color: c.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${p.isExpense || p.kind == 'refund' ? '−' : ''}${money(p.amountCents / 100)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: p.isExpense || p.kind == 'refund'
                          ? c.expense
                          : c.income,
                    ),
                  ),
                  IconButton(
                    tooltip: tr('prop_edit'),
                    icon: Icon(Icons.edit_outlined, color: c.accentStart),
                    onPressed: () => _edit(context, p),
                  ),
                  IconButton(
                    tooltip: tr('common_delete'),
                    icon: Icon(Icons.delete_outline_rounded, color: c.muted),
                    onPressed: () => _delete(context, p),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w800,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(color: c.muted, fontSize: 11)),
      ],
    );
  }
}

/// This month's rent, expenses, net, and deposits held for a property (or all properties when [propertyId] is null).
class MoneyThisMonth extends StatelessWidget {
  const MoneyThisMonth({super.key, required this.book, this.propertyId});

  final PropertyBook book;
  final String? propertyId;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final now = DateTime.now();
    final m = monthMoney(
      book,
      propertyId: propertyId,
      year: now.year,
      month: now.month,
    );
    Widget tile(String label, String value, Color color) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(color: c.muted, fontSize: 12)),
        ],
      ),
    );
    return MonovaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            trf('prop_pay_money_in', {'month': monthLabel(now.year, now.month)}),
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              tile(tr('prop_pay_rent_collected'), money(m.rentCents / 100), c.income),
              tile(tr('prop_pay_expenses'), money(m.expenseCents / 100), c.expense),
              tile(
                tr('prop_pay_net'),
                money(m.netCents / 100),
                m.netCents >= 0 ? c.income : c.expense,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            trf('prop_pay_deposits_held', {'amount': money(m.depositsHeldCents / 100)}),
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
