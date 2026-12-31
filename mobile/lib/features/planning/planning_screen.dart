import 'package:monova_app/core/input_rules.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../shared/calendar_nav.dart';
import '../../state/providers.dart';

/// Monthly budget (overall and per category) and savings goals. Budget spend is calculated from real expenses, including your share of group bills.
class PlanningScreen extends ConsumerStatefulWidget {
  const PlanningScreen({super.key});

  @override
  ConsumerState<PlanningScreen> createState() => _PlanningScreenState();
}

class _PlanningScreenState extends ConsumerState<PlanningScreen> {
  late ({int year, int month}) _period = (year: DateTime.now().year, month: DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final budget = ref.watch(budgetProvider(_period));
    final goals = ref.watch(goalsProvider);

    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('nav_budgets'))),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(budgetProvider(_period));
          ref.invalidate(goalsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            MonthYearNav(
              month: DateTime.utc(_period.year, _period.month, 1),
              onPicked: (d) => setState(() => _period = (year: d.year, month: d.month)),
              onToday: () {
                final now = DateTime.now();
                setState(() => _period = (year: now.year, month: now.month));
              },
            ),
            budget.when(
              loading: () => const LoadingBox(),
              error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(budgetProvider(_period))),
              data: (b) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MonovaCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(tr('ledger_plan_overall'), style: const TextStyle(fontWeight: FontWeight.w700))),
                            TextButton(
                              onPressed: () => FormSheet.show<void>(context, title: tr('ledger_plan_overall'), child: _BudgetForm(period: _period, categoryId: null, current: b.overallBudget)),
                              child: Text(b.overallBudget > 0 ? tr('ledger_plan_change') : tr('ledger_plan_set')),
                            ),
                          ],
                        ),
                        if (b.overallBudget > 0) ...[
                          Text(trf('ledger_plan_spent_of', {'spent': money(b.overallSpent), 'budget': money(b.overallBudget)}), style: TextStyle(color: c.muted)),
                          const SizedBox(height: 10),
                          ProgressBar(
                            value: b.overallPercentUsed,
                            color: b.overallStatus == 'Over' ? c.expense : (b.overallStatus == 'Warning' ? c.warning : c.accentStart),
                          ),
                        ] else
                          Text(tr('ledger_plan_no_overall'), style: TextStyle(color: c.muted)),
                        for (final w in b.warnings) ...[
                          const SizedBox(height: 8),
                          Text(w, style: TextStyle(color: c.warning, fontWeight: FontWeight.w600, fontSize: 12)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (b.lines.isNotEmpty)
                    MonovaCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('ledger_plan_cat_budgets'), style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 12),
                          for (final line in b.lines)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    Expanded(child: Text(line.name)),
                                    Text('${money(line.spent)} / ${money(line.budget)}', style: TextStyle(color: c.muted, fontSize: 12)),
                                  ]),
                                  const SizedBox(height: 6),
                                  ProgressBar(value: line.percentUsed, color: line.status == 'Over' ? c.expense : (line.status == 'Warning' ? c.warning : c.accentStart)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => FormSheet.show<void>(context, title: tr('ledger_plan_cat_budget_title'), child: _CategoryBudgetForm(period: _period)),
                      icon: const Icon(Icons.add_rounded),
                      label: Text(tr('ledger_plan_add_cat')),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: Text(tr('ledger_plan_goals'), style: Theme.of(context).textTheme.titleMedium)),
                TextButton.icon(
                  onPressed: () => FormSheet.show<void>(context, title: tr('ledger_plan_new_goal'), child: const _GoalForm()),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(tr('ledger_plan_goal_btn')),
                ),
              ],
            ),
            goals.when(
              loading: () => const LoadingBox(),
              error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(goalsProvider)),
              data: (list) {
                if (list.isEmpty) {
                  return EmptyState(icon: Icons.savings_rounded, title: tr('ledger_plan_no_goals_title'), message: tr('ledger_plan_no_goals_msg'));
                }
                return Column(
                  children: [
                    for (final g in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: MonovaCard(
                          onTap: () => FormSheet.show<void>(context, title: g.name, child: _ContributeForm(goal: g)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(child: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                                Text('${g.percentComplete.toStringAsFixed(0)}%', style: TextStyle(color: c.income, fontWeight: FontWeight.w800)),
                              ]),
                              const SizedBox(height: 6),
                              Text(trf('ledger_plan_saved_of', {'saved': money(g.saved), 'target': money(g.target)}), style: TextStyle(color: c.muted, fontSize: 12)),
                              const SizedBox(height: 10),
                              ProgressBar(value: g.percentComplete, color: c.income),
                              if (g.monthlyNeeded != null) ...[
                                const SizedBox(height: 8),
                                Text(trf('ledger_plan_save_monthly', {'amount': money(g.monthlyNeeded!), 'date': g.targetDate == null ? '' : dayLabel(g.targetDate!)}),
                                    style: TextStyle(color: c.muted, fontSize: 12)),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _BudgetForm extends ConsumerStatefulWidget {
  const _BudgetForm({required this.period, required this.categoryId, required this.current});

  final ({int year, int month}) period;
  final String? categoryId;
  final double current;

  @override
  ConsumerState<_BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends ConsumerState<_BudgetForm> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: widget.current > 0 ? widget.current.toStringAsFixed(0) : '');
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      await ref.read(repositoryProvider).setBudget(widget.period.year, widget.period.month, parseAmount(_amount.text)!, categoryId: widget.categoryId);
      ref.invalidate(budgetProvider(widget.period));
      ref.invalidate(dashboardProvider);
    }, success: tr('ledger_plan_budget_saved'));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('ledger_plan_monthly_amount'), prefixText: '₹ '), validator: validateAmount),
          const SizedBox(height: 16),
          FilledButton(onPressed: _saving ? null : _save, child: Text(tr('ledger_plan_save_budget'))),
        ],
      ),
    );
  }
}

class _CategoryBudgetForm extends ConsumerStatefulWidget {
  const _CategoryBudgetForm({required this.period});

  final ({int year, int month}) period;

  @override
  ConsumerState<_CategoryBudgetForm> createState() => _CategoryBudgetFormState();
}

class _CategoryBudgetFormState extends ConsumerState<_CategoryBudgetForm> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  String? _categoryId;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false) || _categoryId == null) return;
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      await ref.read(repositoryProvider).setBudget(widget.period.year, widget.period.month, parseAmount(_amount.text)!, categoryId: _categoryId);
      ref.invalidate(budgetProvider(widget.period));
    }, success: tr('ledger_plan_cat_saved'));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(expenseCategoriesProvider);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          categories.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => Text(tr('ledger_plan_cats_err')),
            data: (list) => DropdownButtonFormField<String>(
              isExpanded: true,
              isDense: false,
              itemHeight: null,
              initialValue: _categoryId,
              decoration: InputDecoration(labelText: tr('ledger_category')),
              menuMaxHeight: 260,
              items: [for (final cat in list) DropdownMenuItem(value: cat.id, child: Text(cat.name))],
              onChanged: (v) => setState(() => _categoryId = v),
              validator: (v) => v == null ? tr('ledger_choose_category') : null,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('ledger_plan_monthly_limit'), prefixText: '₹ '), validator: validateAmount),
          const SizedBox(height: 16),
          FilledButton(onPressed: _saving ? null : _save, child: Text(tr('common_save'))),
        ],
      ),
    );
  }
}

class _GoalForm extends ConsumerStatefulWidget {
  const _GoalForm();

  @override
  ConsumerState<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends ConsumerState<_GoalForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _target = TextEditingController();
  DateTime? _targetDate;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      await ref.read(repositoryProvider).addGoal(name: _name.text.trim(), target: parseAmount(_target.text)!, targetDate: _targetDate);
      ref.invalidate(goalsProvider);
    }, success: tr('ledger_plan_goal_created'));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(controller: _name, decoration: InputDecoration(labelText: tr('ledger_plan_goal_name')), validator: (v) => (v == null || v.trim().isEmpty) ? tr('ledger_required') : null),
          const SizedBox(height: 12),
          TextFormField(controller: _target, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('ledger_plan_target'), prefixText: '₹ '), validator: validateAmount),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await pickDate(
                context: context,
                initialDate: DateTime.now().add(const Duration(days: 180)),
                firstDate: DateTime.now(),
                lastDate: DateTime(2100),
              );
              if (picked != null) setState(() => _targetDate = picked);
            },
            icon: const Icon(Icons.flag_rounded, size: 18),
            label: Text(_targetDate == null ? tr('ledger_plan_target_date') : trf('ledger_plan_by', {'date': dayLabel(_targetDate!)})),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _saving ? null : _save, child: Text(tr('ledger_plan_create_goal'))),
        ],
      ),
    );
  }
}

class _ContributeForm extends ConsumerStatefulWidget {
  const _ContributeForm({required this.goal});

  final GoalItem goal;

  @override
  ConsumerState<_ContributeForm> createState() => _ContributeFormState();
}

class _ContributeFormState extends ConsumerState<_ContributeForm> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  String? _accountId;
  bool _withdraw = false;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false) || _accountId == null) return;
    setState(() => _saving = true);
    final value = parseAmount(_amount.text)!;
    final ok = await runAction(context, () async {
      await ref.read(repositoryProvider).contribute(widget.goal.id, accountId: _accountId!, amount: _withdraw ? -value : value);
      ref.invalidate(goalsProvider);
      ref.invalidate(accountsProvider);
      ref.invalidate(dashboardProvider);
    }, success: _withdraw ? tr('ledger_plan_withdrawn') : tr('ledger_plan_added'));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(trf('ledger_plan_saved_line', {'saved': money(widget.goal.saved), 'target': money(widget.goal.target)}), style: TextStyle(color: context.monova.muted)),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: [ButtonSegment(value: false, label: Text(tr('ledger_plan_add_money'))), ButtonSegment(value: true, label: Text(tr('ledger_plan_withdraw')))],
            selected: {_withdraw},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _withdraw = s.first),
          ),
          const SizedBox(height: 12),
          accounts.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => Text(tr('ledger_recurring_accounts_err')),
            data: (list) => DropdownButtonFormField<String>(
              isExpanded: true,
              isDense: false,
              itemHeight: null,
              initialValue: _accountId,
              decoration: InputDecoration(labelText: _withdraw ? tr('ledger_plan_return_acc') : tr('ledger_plan_take_acc')),
              menuMaxHeight: 260,
              items: [for (final a in list.where((a) => a.isActive)) DropdownMenuItem(value: a.id, child: Text('${a.name} · ${money(a.currentBalance)}'))],
              onChanged: (v) => setState(() => _accountId = v),
              validator: (v) => v == null ? tr('ledger_choose_account') : null,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('ledger_amount'), prefixText: '₹ '), validator: validateAmount),
          const SizedBox(height: 16),
          FilledButton(onPressed: _saving ? null : _save, child: Text(_withdraw ? tr('ledger_plan_withdraw') : tr('ledger_plan_add_to_goal'))),
        ],
      ),
    );
  }
}
