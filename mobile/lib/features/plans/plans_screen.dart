import 'package:monova_app/core/input_rules.dart';
import 'package:flutter/material.dart';

import '../../core/entry_store.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/money_plans.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../shared/date_inputs.dart';

int _cents(String text) {
  final v = double.tryParse(text.replaceAll(',', '').trim());
  if (v == null || v < 0) return 0;
  return (v * 100).round();
}

String _id() => DateTime.now().microsecondsSinceEpoch.toString();

/// Budgets, savings goals and recurring money, all on this phone. Works without any network.
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key});

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  List<Budget> _budgets = const [];
  List<SavingsGoal> _goals = const [];
  List<RecurringEntry> _recurring = const [];
  List<MoneyEntry> _entries = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    await PlansStore.runRecurring(now);
    final budgets = await PlansStore.loadBudgets();
    final goals = await PlansStore.loadGoals();
    final recurring = await PlansStore.loadRecurring();
    final entries = await EntryStore.loadEntries();
    if (!mounted) return;
    setState(() {
      _budgets = budgets;
      _goals = goals;
      _recurring = recurring;
      _entries = entries;
      _loaded = true;
    });
  }

  // ---- Budgets ----

  Future<void> _editBudget([Budget? existing]) async {
    final result = await FormSheet.show<Budget>(
      context,
      title: existing == null ? tr('ledger_plans_new_budget') : tr('ledger_plans_edit_budget'),
      child: _BudgetForm(initial: existing),
    );
    if (result == null) return;
    final next = existing == null ? [..._budgets, result] : [for (final b in _budgets) b.id == existing.id ? result : b];
    setState(() => _budgets = next);
    await PlansStore.saveBudgets(next);
  }

  Future<bool> _confirmDelete(String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trf('macc_delete_q', {'name': name})),
        content: Text(tr('plans_delete_body')),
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
    return ok == true;
  }

  Future<void> _deleteBudget(Budget b) async {
    if (!await _confirmDelete(b.category)) return;
    final next = [for (final x in _budgets) if (x.id != b.id) x];
    setState(() => _budgets = next);
    await PlansStore.saveBudgets(next);
  }

  // ---- Goals ----

  Future<void> _editGoal([SavingsGoal? existing]) async {
    final result = await FormSheet.show<SavingsGoal>(
      context,
      title: existing == null ? tr('ledger_plan_new_goal') : tr('ledger_plans_edit_goal'),
      child: _GoalForm(initial: existing),
    );
    if (result == null) return;
    final next = existing == null ? [..._goals, result] : [for (final g in _goals) g.id == existing.id ? result.copyWith() : g];
    setState(() => _goals = next);
    await PlansStore.saveGoals(next);
  }

  Future<void> _addToGoal(SavingsGoal g) async {
    final cents = await FormSheet.show<int>(context, title: trf('ledger_plans_add_to', {'name': g.name}), child: _AmountForm(label: tr('ledger_plans_amount_saved'), action: tr('nav_add')));
    if (cents == null || cents == 0) return;
    final next = [for (final x in _goals) x.id == g.id ? x.withContribution(cents) : x];
    setState(() => _goals = next);
    await PlansStore.saveGoals(next);
  }

  Future<void> _deleteGoal(SavingsGoal g) async {
    if (!await _confirmDelete(g.name)) return;
    final next = [for (final x in _goals) if (x.id != g.id) x];
    setState(() => _goals = next);
    await PlansStore.saveGoals(next);
  }

  // ---- Recurring ----

  Future<void> _editRecurring([RecurringEntry? existing]) async {
    final result = await FormSheet.show<RecurringEntry>(
      context,
      title: existing == null ? tr('ledger_recurring_new_title') : tr('ledger_plans_edit_recurring'),
      child: _RecurringForm(initial: existing),
    );
    if (result == null) return;
    final next = existing == null ? [..._recurring, result] : [for (final r in _recurring) r.id == existing.id ? result : r];
    setState(() => _recurring = next);
    await PlansStore.saveRecurring(next);
    await _load();
  }

  Future<void> _deleteRecurring(RecurringEntry r) async {
    if (!await _confirmDelete(r.title)) return;
    final next = [for (final x in _recurring) if (x.id != r.id) x];
    setState(() => _recurring = next);
    await PlansStore.saveRecurring(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('ledger_plans_title'))),
      body: !_loaded
          ? const LoadingBox()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _Section(
                  title: tr('ledger_plans_monthly_budgets'),
                  subtitle: tr('ledger_plans_budgets_sub'),
                  actionLabel: tr('ledger_plans_add_budget'),
                  onAction: () => _editBudget(),
                  empty: tr('ledger_plans_budgets_empty'),
                  isEmpty: _budgets.isEmpty,
                  children: [
                    for (final b in _budgets) _budgetTile(b, c, now),
                  ],
                ),
                const SizedBox(height: 18),
                _Section(
                  title: tr('ledger_plan_goals'),
                  subtitle: tr('ledger_plans_goals_sub'),
                  actionLabel: tr('ledger_plans_add_goal'),
                  onAction: () => _editGoal(),
                  empty: tr('ledger_plans_goals_empty'),
                  isEmpty: _goals.isEmpty,
                  children: [
                    for (final g in _goals) _goalTile(g, c),
                  ],
                ),
                const SizedBox(height: 18),
                _Section(
                  title: tr('ledger_plans_recurring_title'),
                  subtitle: tr('ledger_plans_recurring_sub'),
                  actionLabel: tr('ledger_plans_add_recurring'),
                  onAction: () => _editRecurring(),
                  empty: tr('ledger_plans_recurring_empty'),
                  isEmpty: _recurring.isEmpty,
                  children: [
                    for (final r in _recurring) _recurringTile(r, c),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _budgetTile(Budget b, MonovaColors c, DateTime now) {
    final spent = spentInCategory(_entries, b.category, now.year, now.month);
    final status = BudgetStatus(spentCents: spent, limitCents: b.limitCents);
    final color = switch (status.state) {
      BudgetState.over => c.expense,
      BudgetState.nearLimit => c.warning,
      BudgetState.ok => c.income,
    };
    final note = switch (status.state) {
      BudgetState.over => trf('ledger_plans_over', {'amount': money(-status.remainingCents / 100)}),
      BudgetState.nearLimit => trf('ledger_plans_near', {'amount': money(status.remainingCents / 100)}),
      BudgetState.ok => trf('ledger_plans_left', {'amount': money(status.remainingCents / 100)}),
    };
    return _Tile(
      title: b.category,
      subtitle: trf('ledger_plans_budget_line', {
        'spent': money(spent / 100),
        'limit': money(b.limitCents / 100),
        'month': monthLabel(now.year, now.month),
        'note': note,
      }),
      progress: status.used.clamp(0.0, 1.0),
      color: color,
      onEdit: () => _editBudget(b),
      onDelete: () => _deleteBudget(b),
    );
  }

  Widget _goalTile(SavingsGoal g, MonovaColors c) {
    return _Tile(
      title: g.name,
      subtitle: g.reached
          ? trf('ledger_plans_reached', {'amount': money(g.savedCents / 100)})
          : trf('ledger_plans_goal_line', {
                'saved': money(g.savedCents / 100),
                'target': money(g.targetCents / 100),
                'remaining': money(g.remainingCents / 100),
              }) +
              (g.dueDate == null ? '' : trf('ledger_plans_by_date', {'date': dayLabel(g.dueDate!)})),
      progress: g.progress,
      color: g.reached ? c.income : c.accentStart,
      actionLabel: g.reached ? null : tr('ledger_plan_add_money'),
      onAction: g.reached ? null : () => _addToGoal(g),
      onEdit: () => _editGoal(g),
      onDelete: () => _deleteGoal(g),
    );
  }

  Widget _recurringTile(RecurringEntry r, MonovaColors c) {
    return _Tile(
      title: r.title,
      subtitle: '${r.income ? tr('add_income') : tr('ledger_plans_spending')} · ${trf('ledger_plans_recurring_line', {'amount': money(r.cents / 100), 'day': r.dayOfMonth})}'
          '${r.lastCreatedMonth.isEmpty ? '' : trf('ledger_plans_last_added', {'month': r.lastCreatedMonth})}',
      color: r.income ? c.income : c.expense,
      onEdit: () => _editRecurring(r),
      onDelete: () => _deleteRecurring(r),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
    required this.empty,
    required this.isEmpty,
    required this.children,
  });

  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;
  final String empty;
  final bool isEmpty;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SectionTitle(title),
            TextButton.icon(onPressed: onAction, icon: const Icon(Icons.add_rounded, size: 18), label: Text(actionLabel)),
          ],
        ),
        Text(subtitle, style: TextStyle(color: c.muted, fontSize: 12)),
        const SizedBox(height: 8),
        if (isEmpty) MonovaCard(child: Text(empty, style: TextStyle(color: c.muted))) else ...children,
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onEdit,
    required this.onDelete,
    this.progress,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final Color color;
  final double? progress;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MonovaCard(
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        onTap: onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
                if (onAction != null && actionLabel != null)
                  TextButton(onPressed: onAction, child: Text(actionLabel!)),
                IconButton(tooltip: tr('ledger_edit'), icon: Icon(Icons.edit_outlined, color: c.accentStart), onPressed: onEdit),
                IconButton(tooltip: tr('common_delete'), icon: Icon(Icons.delete_outline_rounded, color: c.muted), onPressed: onDelete),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(subtitle, style: TextStyle(color: c.muted, fontSize: 12, height: 1.4)),
            ),
            if (progress != null) ...[
              const SizedBox(height: 8),
              ProgressBar(value: progress!, color: color),
            ],
          ],
        ),
      ),
    );
  }
}

class _BudgetForm extends StatefulWidget {
  const _BudgetForm({this.initial});

  final Budget? initial;

  @override
  State<_BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends State<_BudgetForm> {
  late final _category = TextEditingController(text: widget.initial?.category ?? '');
  late final _limit = TextEditingController(
    text: widget.initial == null ? '' : (widget.initial!.limitCents / 100).toStringAsFixed(0),
  );
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _category.dispose();
    _limit.dispose();
    super.dispose();
  }

  void _save() {
    final category = _category.text.trim();
    final cents = _cents(_limit.text);
    if (category.isEmpty) {
      setState(() => _error = tr('ledger_plans_cat_req'));
      return;
    }
    if (cents <= 0) {
      setState(() => _error = tr('ledger_plans_limit_req'));
      return;
    }
    Navigator.of(context).pop(Budget(id: widget.initial?.id ?? _id(), category: category, limitCents: cents));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), controller: _category, autofocus: widget.initial == null, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: tr('ledger_category'))),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _limit, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('ledger_plan_monthly_limit'), prefixText: '₹ ')),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(tr('ledger_plan_save_budget'))),
      ],
    );
  }
}

class _GoalForm extends StatefulWidget {
  const _GoalForm({this.initial});

  final SavingsGoal? initial;

  @override
  State<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<_GoalForm> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _target = TextEditingController(
    text: widget.initial == null ? '' : (widget.initial!.targetCents / 100).toStringAsFixed(0),
  );
  late DateTime? _due = widget.initial?.dueDate;
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final cents = _cents(_target.text);
    if (name.isEmpty) {
      setState(() => _error = tr('ledger_plans_goal_req'));
      return;
    }
    if (cents <= 0) {
      setState(() => _error = tr('ledger_plans_goal_amt_req'));
      return;
    }
    final base = widget.initial;
    Navigator.of(context).pop(SavingsGoal(
      id: base?.id ?? _id(),
      name: name,
      targetCents: cents,
      savedCents: base?.savedCents ?? 0,
      dueDate: _due,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), controller: _name, autofocus: widget.initial == null, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: tr('ledger_plans_goal_name'))),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _target, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('ledger_plans_target_amt'), prefixText: '₹ ')),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('ledger_plans_set_date')),
          value: _due != null,
          onChanged: (v) => setState(() => _due = v ? DateTime.now().add(const Duration(days: 180)) : null),
        ),
        if (_due != null) DateSelector(label: tr('ledger_plans_reach_by'), value: _due, firstYear: DateTime.now().year, lastYear: DateTime.now().year + 20, onChanged: (d) => setState(() => _due = d)),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(tr('ledger_plans_save_goal'))),
      ],
    );
  }
}

/// Returns the amount in cents, or null when cancelled.
class _AmountForm extends StatefulWidget {
  const _AmountForm({required this.label, required this.action});

  final String label;
  final String action;

  @override
  State<_AmountForm> createState() => _AmountFormState();
}

class _AmountFormState extends State<_AmountForm> {
  final _amount = TextEditingController();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final cents = _cents(_amount.text);
    if (cents <= 0) {
      setState(() => _error = tr('ledger_plans_gt_zero'));
      return;
    }
    Navigator.of(context).pop(cents);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), controller: _amount, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: widget.label, prefixText: '₹ ')),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(widget.action)),
      ],
    );
  }
}

class _RecurringForm extends StatefulWidget {
  const _RecurringForm({this.initial});

  final RecurringEntry? initial;

  @override
  State<_RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends State<_RecurringForm> {
  late final _title = TextEditingController(text: widget.initial?.title ?? '');
  late final _category = TextEditingController(text: widget.initial?.category ?? '');
  late final _amount = TextEditingController(
    text: widget.initial == null ? '' : (widget.initial!.cents / 100).toStringAsFixed(0),
  );
  late bool _income = widget.initial?.income ?? false;
  late int _day = widget.initial?.dayOfMonth ?? 1;
  late DateTime _start = widget.initial?.startDate ?? DateTime.now();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    final cents = _cents(_amount.text);
    if (title.isEmpty) {
      setState(() => _error = tr('ledger_plans_name_it_req'));
      return;
    }
    if (cents <= 0) {
      setState(() => _error = tr('ledger_plans_amount_req'));
      return;
    }
    final base = widget.initial;
    Navigator.of(context).pop(RecurringEntry(
      id: base?.id ?? _id(),
      title: title,
      category: _category.text.trim().isEmpty ? (_income ? 'Salary' : 'Other') : _category.text.trim(),
      cents: cents,
      income: _income,
      dayOfMonth: _day,
      startDate: DateTime(_start.year, _start.month, _start.day),
      lastCreatedMonth: base?.lastCreatedMonth ?? '',
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(tr('ledger_plans_spending'))),
            ButtonSegment(value: true, label: Text(tr('add_income'))),
          ],
          selected: {_income},
          onSelectionChanged: (s) => setState(() => _income = s.first),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _title, autofocus: widget.initial == null, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: tr('ledger_sip_name_label'), helperText: tr('ledger_plans_emi_help'))),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _category, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: tr('ledger_plans_cat_example'))),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('ledger_plans_amount_month'), prefixText: '₹ ')),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: _day,
          decoration: InputDecoration(labelText: tr('ledger_plans_day')),
          items: [for (var d = 1; d <= 28; d++) DropdownMenuItem(value: d, child: Text('$d'))],
          onChanged: (v) => setState(() => _day = v ?? _day),
        ),
        const SizedBox(height: 12),
        DateSelector(label: tr('ledger_plans_starts_from'), value: _start, firstYear: DateTime.now().year - 5, lastYear: DateTime.now().year + 5, onChanged: (d) => setState(() => _start = d)),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(tr('common_save'))),
      ],
    );
  }
}
