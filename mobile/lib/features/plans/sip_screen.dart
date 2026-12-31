import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/sip.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../shared/date_inputs.dart';

String _id() => DateTime.now().microsecondsSinceEpoch.toString();

/// SIPs and monthly savings: what is due this month, what is still unpaid, and what has been invested.
class SipScreen extends StatefulWidget {
  const SipScreen({super.key});

  @override
  State<SipScreen> createState() => _SipScreenState();
}

class _SipScreenState extends State<SipScreen> {
  List<SipPlan> _plans = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final plans = await SipStore.load();
    if (mounted) {
      setState(() {
      _plans = plans;
      _loaded = true;
    });
    }
  }

  Future<void> _store(List<SipPlan> next) async {
    setState(() => _plans = next);
    await SipStore.save(next);
  }

  Future<void> _edit([SipPlan? existing]) async {
    final result = await FormSheet.show<SipPlan>(
      context,
      title: existing == null ? tr('ledger_sip_new_title') : tr('ledger_sip_edit_title'),
      child: _SipForm(initial: existing),
    );
    if (result == null) return;
    await _store(existing == null ? [..._plans, result] : [for (final p in _plans) p.id == existing.id ? result : p]);
  }

  Future<void> _togglePaid(SipPlan p, String month, bool paid) async {
    final months = paid ? [...p.paidMonths, month] : [for (final m in p.paidMonths) if (m != month) m];
    await _store([for (final x in _plans) x.id == p.id ? x.copyWith(paidMonths: months) : x]);
  }

  Future<void> _updateValue(SipPlan p) async {
    final cents = await FormSheet.show<int>(context, title: trf('ledger_sip_value_title', {'name': p.name}), child: const _ValueForm());
    if (cents == null) return;
    await _store([for (final x in _plans) x.id == p.id ? x.copyWith(currentValueCents: cents) : x]);
  }

  Future<void> _delete(SipPlan p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trf('ledger_sip_delete_q', {'name': p.name})),
        content: Text(tr('ledger_sip_delete_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.monova.expense),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('common_delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store([for (final x in _plans) if (x.id != p.id) x]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final now = DateTime.now();
    final pending = _plans.fold<int>(0, (s, p) => s + pendingCents(p, now));
    final invested = _plans.fold<int>(0, (s, p) => s + p.investedCents);
    final value = _plans.fold<int>(0, (s, p) => s + (p.currentValueCents ?? 0));
    final dueThisMonth = _plans.fold<int>(0, (s, p) => s + (sipStateFor(p, now) == SipState.paid ? 0 : p.monthlyCents));
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('ledger_svc_sip'))),
      bottomNavigationBar: _loaded && _plans.isNotEmpty
          ? PageActionBar(onPressed: () => _edit(), icon: const Icon(Icons.add_rounded), label: Text(tr('ledger_sip_add_btn')))
          : null,
      body: !_loaded
          ? const LoadingBox()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                if (_plans.isNotEmpty) ...[
                  MonovaCard(
                    gradient: c.hero,
                    padding: const EdgeInsets.all(18),
                    child: Wrap(
                      spacing: 18,
                      runSpacing: 12,
                      children: [
                        _Figure(label: tr('ledger_sip_due_month'), value: money(dueThisMonth / 100)),
                        _Figure(label: tr('ledger_sip_unpaid'), value: money(pending / 100)),
                        _Figure(label: tr('ledger_sip_total_invested'), value: money(invested / 100)),
                        _Figure(label: tr('ledger_sip_value_noted'), value: value == 0 ? '—' : money(value / 100)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (_plans.isEmpty)
                  EmptyState(
                    icon: Icons.trending_up_rounded,
                    title: tr('ledger_sip_empty_title'),
                    message: tr('ledger_sip_empty_msg'),
                    actionLabel: tr('ledger_sip_add_first'),
                    onAction: () => _edit(),
                  ),
                for (final p in _plans) ...[
                  _PlanCard(
                    plan: p,
                    now: now,
                    onPaid: (m, v) => _togglePaid(p, m, v),
                    onEdit: () => _edit(p),
                    onValue: () => _updateValue(p),
                    onDelete: () => _delete(p),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.now, required this.onPaid, required this.onEdit, required this.onValue, required this.onDelete});

  final SipPlan plan;
  final DateTime now;
  final void Function(String month, bool paid) onPaid;
  final VoidCallback onEdit;
  final VoidCallback onValue;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final state = sipStateFor(plan, now);
    final key = monthKeyOf(now);
    final missed = missedMonths(plan, now);
    final due = dueDateFor(plan, now.year, now.month);
    final (label, color) = switch (state) {
      SipState.paid => (tr('ledger_sip_paid_month'), c.income),
      SipState.pending => (tr('ledger_sip_due_today'), c.expense),
      SipState.overdue => (tr('ledger_sip_overdue'), c.expense),
      SipState.notYet => (trf('ledger_sip_due_on', {'date': dayLabel(due)}), c.muted),
    };
    final unit = plan.paidMonths.length == 1 ? tr('ledger_sip_month_one') : tr('ledger_sip_month_many');
    final valuePart = plan.currentValueCents == null ? '' : trf('ledger_sip_value_part', {'value': money(plan.currentValueCents! / 100)});
    final investedLine = trf('ledger_sip_invested', {
      'amount': money(plan.investedCents / 100),
      'count': plan.paidMonths.length,
      'unit': unit,
      'value': valuePart,
    });
    return MonovaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(plan.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
              IconButton(tooltip: tr('ledger_edit'), icon: Icon(Icons.edit_outlined, color: c.accentStart), onPressed: onEdit),
              IconButton(tooltip: tr('common_delete'), icon: Icon(Icons.delete_outline_rounded, color: c.muted), onPressed: onDelete),
            ],
          ),
          Text(trf('ledger_sip_every_month', {'amount': money(plan.monthlyCents / 100), 'day': plan.dayOfMonth}), style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700))),
              if (state != SipState.notYet)
                FilledButton.tonal(
                  onPressed: () => onPaid(key, state != SipState.paid),
                  child: Text(state == SipState.paid ? tr('ledger_sip_undo') : tr('ledger_sip_mark_paid')),
                ),
            ],
          ),
          if (missed.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              trf('ledger_sip_missed', {'months': missed.join(', '), 'amount': money((missed.length * plan.monthlyCents) / 100)}),
              style: TextStyle(color: c.expense, fontSize: 12),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in missed)
                  OutlinedButton(onPressed: () => onPaid(m, true), child: Text(trf('ledger_sip_paid_m', {'month': m}))),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  investedLine,
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ),
              TextButton(onPressed: onValue, child: Text(tr('ledger_sip_note_value'))),
            ],
          ),
        ],
      ),
    );
  }
}

class _SipForm extends StatefulWidget {
  const _SipForm({this.initial});

  final SipPlan? initial;

  @override
  State<_SipForm> createState() => _SipFormState();
}

class _SipFormState extends State<_SipForm> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _amount = TextEditingController(
    text: widget.initial == null ? '' : (widget.initial!.monthlyCents / 100).toStringAsFixed(0),
  );
  late int _day = widget.initial?.dayOfMonth ?? DateTime.now().day.clamp(1, 28);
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
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final rupees = double.tryParse(_amount.text.replaceAll(',', '').trim()) ?? 0;
    if (name.isEmpty) {
      setState(() => _error = tr('ledger_sip_name_req'));
      return;
    }
    if (rupees <= 0) {
      setState(() => _error = tr('ledger_sip_amount_req'));
      return;
    }
    final base = widget.initial;
    Navigator.of(context).pop(SipPlan(
      id: base?.id ?? _id(),
      name: name,
      monthlyCents: (rupees * 100).round(),
      dayOfMonth: _day,
      startDate: DateTime(_start.year, _start.month, _start.day),
      paidMonths: base?.paidMonths ?? const [],
      currentValueCents: base?.currentValueCents,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), controller: _name, autofocus: widget.initial == null, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: tr('ledger_sip_name_label'))),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: tr('ledger_sip_amount_label'), prefixText: '₹ ')),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          isExpanded: true,
          itemHeight: null,
          initialValue: _day,
          decoration: InputDecoration(label: MonovaFieldLabel(tr('ledger_sip_day_label'))),
          items: [for (var d = 1; d <= 28; d++) DropdownMenuItem(value: d, child: Text('$d'))],
          onChanged: (v) => setState(() => _day = v ?? _day),
        ),
        const SizedBox(height: 12),
        DateSelector(label: tr('ledger_sip_started'), value: _start, firstYear: DateTime.now().year - 30, lastYear: DateTime.now().year, onChanged: (d) => setState(() => _start = d)),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(widget.initial == null ? tr('ledger_sip_save_new') : tr('ledger_save_changes'))),
      ],
    );
  }
}

class _ValueForm extends StatefulWidget {
  const _ValueForm();

  @override
  State<_ValueForm> createState() => _ValueFormState();
}

class _ValueFormState extends State<_ValueForm> {
  final _value = TextEditingController();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _save() {
    final rupees = double.tryParse(_value.text.replaceAll(',', '').trim());
    if (rupees == null || rupees < 0) {
      setState(() => _error = tr('ledger_sip_value_req'));
      return;
    }
    Navigator.of(context).pop((rupees * 100).round());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), controller: _value, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: tr('ledger_sip_current_value'), prefixText: '₹ ')),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(tr('ledger_sip_value_help'), style: TextStyle(color: c.muted, fontSize: 12)),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(tr('ledger_sip_save_value'))),
      ],
    );
  }
}
