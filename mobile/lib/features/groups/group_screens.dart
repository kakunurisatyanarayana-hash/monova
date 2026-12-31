import 'package:monova_app/core/input_rules.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/finance_repository.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../tools/tools_screens.dart';
import '../../core/i18n.dart';

/// Groups you split bills with. Balances are calculated by the server, so every device shows the same numbers.
class GroupsScreen extends ConsumerWidget {
  const GroupsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.monova;
    if (!ref.watch(sessionProvider).isSignedIn) {
      return Scaffold(
        appBar: AppBar(title: MonovaPageTitle(tr('nav_groups'))),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            MonovaCard(
              onTap: () => context.push('/tools/split'),
              child: Row(
                children: [
                  Icon(Icons.call_split_rounded, color: c.accentStart),
                  const SizedBox(width: 12),
                  Expanded(child: Text(tr('grp_split_bill_now'), style: const TextStyle(fontWeight: FontWeight.w700))),
                  Icon(Icons.chevron_right_rounded, color: c.muted),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SignInGate(
              title: tr('grp_save_title'),
              message: tr('grp_save_msg'),
              actionLabel: tr('grp_save_action'),
            ),
          ],
        ),
      );
    }
    final groups = ref.watch(groupsProvider);
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('nav_groups'))),
      bottomNavigationBar: PageActionBar(
        backgroundColor: c.accentStart,
        foregroundColor: c.onAccent,
        onPressed: () => FormSheet.show<void>(context, title: tr('grp_new_group'), child: const _NewGroupForm()),
        icon: const Icon(Icons.group_add_rounded),
        label: Text(tr('grp_group')),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(groupsProvider.future),
        child: groups.when(
          loading: () => const LoadingBox(),
          error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(groupsProvider)),
          data: (list) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              if (list.isEmpty)
                EmptyState(
                  icon: Icons.groups_rounded,
                  title: tr('grp_empty_title'),
                  message: tr('grp_empty_msg'),
                  actionLabel: tr('grp_create_a_group'),
                  onAction: () => FormSheet.show<void>(context, title: tr('grp_new_group'), child: const _NewGroupForm()),
                ),
              for (final g in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: MonovaCard(
                    onTap: () => context.push('/groups/${g.id}'),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(16)),
                          child: Text(g.emoji ?? '👥', style: const TextStyle(fontSize: 22)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(g.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                              Text(trf('grp_people_count', {'n': g.memberCount}), style: TextStyle(color: c.muted, fontSize: 12)),
                            ],
                          ),
                        ),
                        _NetBadge(net: g.yourNet),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NetBadge extends StatelessWidget {
  const _NetBadge({required this.net});

  final double net;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    if (net.abs() < 0.005) return Text(tr('grp_settled'), style: TextStyle(color: c.muted, fontWeight: FontWeight.w600));
    final owed = net > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(owed ? tr('grp_you_are_owed') : tr('grp_you_owe'), style: TextStyle(color: c.muted, fontSize: 11)),
        AmountText(money(net.abs()), tone: owed ? AmountTone.income : AmountTone.expense, size: 14),
      ],
    );
  }
}

class _NewGroupForm extends ConsumerStatefulWidget {
  const _NewGroupForm();

  @override
  ConsumerState<_NewGroupForm> createState() => _NewGroupFormState();
}

class _NewGroupFormState extends ConsumerState<_NewGroupForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _emoji = TextEditingController(text: '👥');
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _emoji.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    String? newId;
    final ok = await runAction(context, () async {
      final group = await ref.read(repositoryProvider).createGroup(_name.text.trim(), emoji: _emoji.text.trim());
      newId = group.id;
      ref.invalidate(groupsProvider);
    }, success: tr('grp_created'));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok && newId != null) {
      Navigator.of(context).maybePop();
      context.push('/groups/$newId');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(controller: _name, decoration: InputDecoration(label: MonovaFieldLabel(tr('grp_name_label'))), validator: (v) => (v == null || v.trim().isEmpty) ? tr('grp_required') : null),
          const SizedBox(height: 12),
          TextFormField(controller: _emoji, decoration: InputDecoration(labelText: tr('grp_emoji'))),
          const SizedBox(height: 16),
          FilledButton(onPressed: _saving ? null : _save, child: Text(tr('grp_create_btn'))),
        ],
      ),
    );
  }
}

class GroupDetailScreen extends ConsumerWidget {
  const GroupDetailScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(groupDetailProvider(id));
    final balances = ref.watch(groupBalancesProvider(id));
    final expenses = ref.watch(groupExpensesProvider(id));
    final c = context.monova;

    void refreshAll() {
      ref.invalidate(groupDetailProvider(id));
      ref.invalidate(groupBalancesProvider(id));
      ref.invalidate(groupExpensesProvider(id));
      ref.invalidate(groupsProvider);
      ref.invalidate(dashboardProvider);
    }

    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(detail.maybeWhen(data: (d) => '${d.emoji ?? ''} ${d.name}'.trim(), orElse: () => tr('grp_group'))),
        actions: [
          IconButton(
            tooltip: tr('grp_add_person'),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            onPressed: () => FormSheet.show<void>(context, title: tr('grp_add_person'), child: _AddMemberForm(groupId: id)),
          ),
        ],
      ),
      bottomNavigationBar: detail.maybeWhen(
        data: (d) => PageActionBar(
          backgroundColor: c.accentStart,
          foregroundColor: c.onAccent,
          onPressed: () => FormSheet.show<void>(context, title: tr('grp_split_expense'), child: _GroupExpenseForm(groupId: id, members: d.members)),
          icon: const Icon(Icons.receipt_long_rounded),
          label: Text(tr('add_expense')),
        ),
        orElse: () => null,
      ),
      body: RefreshIndicator(
        onRefresh: () async => refreshAll(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: [
            balances.when(
              loading: () => const LoadingBox(),
              error: (e, _) => ErrorState(error: e, onRetry: refreshAll),
              data: (b) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MonovaCard(
                    gradient: c.hero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('grp_your_position'), style: TextStyle(color: c.onAccent.withValues(alpha: 0.8), fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text(
                          b.yourNet.abs() < 0.005 ? tr('grp_all_settled') : (b.yourNet > 0 ? trf('grp_owed_to_you', {'amt': money(b.yourNet)}) : trf('grp_you_owe_amt', {'amt': money(-b.yourNet)})),
                          style: TextStyle(color: c.onAccent, fontSize: 24, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionTitle(tr('grp_who_pays_whom')),
                  const SizedBox(height: 8),
                  if (b.suggestions.isEmpty)
                    MonovaCard(child: Text(tr('grp_everyone_settled'), style: TextStyle(color: c.muted)))
                  else
                    for (final s in b.suggestions)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: MonovaCard(
                          child: Row(
                            children: [
                              Expanded(child: Text('${s.fromName} → ${s.toName}', style: const TextStyle(fontWeight: FontWeight.w600))),
                              AmountText(money(s.amount), size: 15),
                              if (detail.maybeWhen(data: (d) => d.members.any((m) => m.isSelf && (m.id == s.fromMemberId || m.id == s.toMemberId)), orElse: () => false)) ...[
                                const SizedBox(width: 8),
                                FilledButton.tonal(
                                  onPressed: () => FormSheet.show<void>(context, title: tr('grp_settle_up'), child: _SettleForm(groupId: id, suggestion: s)),
                                  child: Text(tr('grp_settle')),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                  const SizedBox(height: 16),
                  SectionTitle(tr('grp_members')),
                  const SizedBox(height: 8),
                  MonovaCard(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final m in b.members)
                          Chip(
                            avatar: CircleAvatar(child: Text(m.name.isEmpty ? '?' : m.name[0].toUpperCase(), style: const TextStyle(fontSize: 12))),
                            label: Text(m.isSelf ? tr('grp_you') : m.name),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionTitle(tr('grp_expenses')),
            const SizedBox(height: 8),
            expenses.when(
              loading: () => const LoadingBox(),
              error: (e, _) => ErrorState(error: e, onRetry: refreshAll),
              data: (page) => page.items.isEmpty
                  ? EmptyState(icon: Icons.receipt_long_rounded, title: tr('grp_no_shared_title'), message: tr('grp_no_shared_msg'))
                  : MonovaCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          for (final e in page.items)
                            ListTile(
                              onLongPress: () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    scrollable: true,
                                    title: Text(tr('grp_delete_expense_q')),
                                    content: Text(tr('grp_delete_expense_msg')),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
                                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('common_delete'))),
                                    ],
                                  ),
                                );
                                if (ok != true) return;
                                if (!context.mounted) { return; }
                                await runAction(context, () => ref.read(repositoryProvider).deleteGroupExpense(id, e.id), success: tr('grp_deleted'));
                                refreshAll();
                              },
                              title: Text(e.description),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(trf('grp_paid_by_when', {'names': e.payerNames.join(', '), 'when': relativeDay(e.occurredOn)}), style: TextStyle(color: c.muted)),
                                  AmountText(money(e.amount), size: 14),
                                  Text(trf('grp_your_share', {'amt': money(e.yourShare)}), style: TextStyle(color: c.muted, fontSize: 11)),
                                ],
                              ),
                            ),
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

class _AddMemberForm extends ConsumerStatefulWidget {
  const _AddMemberForm({required this.groupId});

  final String groupId;

  @override
  ConsumerState<_AddMemberForm> createState() => _AddMemberFormState();
}

class _AddMemberFormState extends ConsumerState<_AddMemberForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      await ref.read(repositoryProvider).addMember(widget.groupId, _name.text.trim());
      ref.invalidate(groupDetailProvider(widget.groupId));
      ref.invalidate(groupBalancesProvider(widget.groupId));
    }, success: tr('grp_added'));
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
          TextFormField(controller: _name, decoration: InputDecoration(labelText: tr('grp_name')), validator: (v) => (v == null || v.trim().isEmpty) ? tr('grp_required') : null),
          const SizedBox(height: 8),
          Text(tr('grp_member_note'), style: TextStyle(color: context.monova.muted, fontSize: 12)),
          const SizedBox(height: 16),
          FilledButton(onPressed: _saving ? null : _save, child: Text(tr('grp_add_btn'))),
        ],
      ),
    );
  }
}

class _SettleForm extends ConsumerStatefulWidget {
  const _SettleForm({required this.groupId, required this.suggestion});

  final String groupId;
  final SuggestedPayment suggestion;

  @override
  ConsumerState<_SettleForm> createState() => _SettleFormState();
}

class _SettleFormState extends ConsumerState<_SettleForm> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: widget.suggestion.amount.toStringAsFixed(2));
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
      await ref.read(repositoryProvider).settle(
            widget.groupId,
            from: widget.suggestion.fromMemberId,
            to: widget.suggestion.toMemberId,
            amount: parseAmount(_amount.text)!,
            accountId: _accountId!,
          );
      ref.invalidate(groupBalancesProvider(widget.groupId));
      ref.invalidate(groupDetailProvider(widget.groupId));
      ref.invalidate(groupsProvider);
      ref.invalidate(accountsProvider);
      ref.invalidate(dashboardProvider);
    }, success: tr('grp_settlement_recorded'));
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
          Text(trf('grp_settle_part', {'from': widget.suggestion.fromName, 'to': widget.suggestion.toName}), style: TextStyle(color: context.monova.muted)),
          const SizedBox(height: 12),
          accounts.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => Text(tr('grp_accounts_load_err')),
            data: (list) => DropdownButtonFormField<String>(
              isExpanded: true,
              isDense: false,
              itemHeight: null,
              initialValue: _accountId,
              decoration: InputDecoration(labelText: tr('grp_account_moves')),
              menuMaxHeight: 260,
              items: [for (final a in list.where((a) => a.isActive)) DropdownMenuItem(value: a.id, child: Text('${a.name} · ${money(a.currentBalance)}'))],
              onChanged: (v) => setState(() => _accountId = v),
              validator: (v) => v == null ? tr('grp_choose_account') : null,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('grp_amount'), prefixText: '₹ '), validator: validateAmount),
          const SizedBox(height: 16),
          FilledButton(onPressed: _saving ? null : _save, child: Text(tr('grp_record_settlement'))),
        ],
      ),
    );
  }
}

/// Splits a shared bill. Equal divides evenly; Exact, Percent and Shares take one value per person.
class _GroupExpenseForm extends ConsumerStatefulWidget {
  const _GroupExpenseForm({required this.groupId, required this.members});

  final String groupId;
  final List<GroupMemberItem> members;

  @override
  ConsumerState<_GroupExpenseForm> createState() => _GroupExpenseFormState();
}

class _GroupExpenseFormState extends ConsumerState<_GroupExpenseForm> {
  final _formKey = GlobalKey<FormState>();
  final _description = TextEditingController();
  final _amount = TextEditingController();
  late String _payerId = widget.members.firstWhere((m) => m.isSelf, orElse: () => widget.members.first).id;
  String? _accountId;
  String _mode = 'Equal';
  late final Set<String> _included = widget.members.map((m) => m.id).toSet();
  final Map<String, TextEditingController> _values = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final m in widget.members) {
      _values[m.id] = TextEditingController();
    }
  }

  @override
  void dispose() {
    _description.dispose();
    _amount.dispose();
    for (final c in _values.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _payerIsSelf => widget.members.any((m) => m.id == _payerId && m.isSelf);

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final amount = parseAmount(_amount.text)!;
    final participants = widget.members.where((m) => _included.contains(m.id)).toList();
    if (participants.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('grp_choose_sharers'))));
      return;
    }
    if (_payerIsSelf && _accountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('grp_choose_paid_account'))));
      return;
    }

    final body = <String, dynamic>{
      'description': _description.text.trim(),
      'amount': amount,
      'occurredOn': ymd(DateTime.now()),
      'categoryId': null,
      'splitMode': _mode,
      'paidFromAccountId': _payerIsSelf ? _accountId : null,
      'payers': [
        {'memberId': _payerId, 'amount': amount},
      ],
      'participants': [
        for (final m in participants)
          {
            'memberId': m.id,
            'value': _mode == 'Equal' ? null : double.tryParse(_values[m.id]!.text.trim()),
          },
      ],
    };

    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      await ref.read(repositoryProvider).addGroupExpense(widget.groupId, body);
      ref.invalidate(groupBalancesProvider(widget.groupId));
      ref.invalidate(groupExpensesProvider(widget.groupId));
      ref.invalidate(groupsProvider);
      ref.invalidate(accountsProvider);
      ref.invalidate(dashboardProvider);
    }, success: tr('grp_expense_split_done'));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final accounts = ref.watch(accountsProvider);
    final hint = switch (_mode) {
      'Exact' => tr('grp_hint_exact'),
      'Percent' => tr('grp_hint_percent'),
      'Shares' => tr('grp_hint_shares'),
      _ => tr('grp_hint_equal'),
    };

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(controller: _description, decoration: InputDecoration(labelText: tr('grp_what_for')), validator: (v) => (v == null || v.trim().isEmpty) ? tr('grp_required') : null),
          const SizedBox(height: 12),
          TextFormField(controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('grp_total_amount'), prefixText: '₹ '), validator: validateAmount),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            isExpanded: true,
            isDense: false,
            itemHeight: null,
            initialValue: _payerId,
            decoration: InputDecoration(label: MonovaFieldLabel(tr('grp_paid_by_label'))),
            menuMaxHeight: 260,
            items: [for (final m in widget.members) DropdownMenuItem(value: m.id, child: Text(m.isSelf ? tr('grp_you') : m.name))],
            onChanged: (v) => setState(() => _payerId = v!),
          ),
          if (_payerIsSelf) ...[
            const SizedBox(height: 12),
            accounts.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => Text(tr('grp_accounts_load_err')),
              data: (list) => DropdownButtonFormField<String>(
                isExpanded: true,
                isDense: false,
                itemHeight: null,
                initialValue: _accountId,
                decoration: InputDecoration(label: MonovaFieldLabel(tr('grp_paid_from_account'))),
                menuMaxHeight: 260,
                items: [for (final a in list.where((a) => a.isActive)) DropdownMenuItem(value: a.id, child: Text('${a.name} · ${money(a.currentBalance)}'))],
                onChanged: (v) => setState(() => _accountId = v),
              ),
            ),
          ],
          const SizedBox(height: 16),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'Equal', label: Text(tr('grp_mode_equal'))),
              ButtonSegment(value: 'Exact', label: Text(tr('grp_mode_exact'))),
              ButtonSegment(value: 'Percent', label: Text('%')),
              ButtonSegment(value: 'Shares', label: Text(tr('grp_mode_shares'))),
            ],
            selected: {_mode},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _mode = s.first),
          ),
          const SizedBox(height: 8),
          Text(hint, style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 8),
          for (final m in widget.members)
            Row(
              children: [
                Checkbox(
                  value: _included.contains(m.id),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      _included.add(m.id);
                    } else {
                      _included.remove(m.id);
                    }
                  }),
                ),
                Expanded(child: Text(m.isSelf ? tr('grp_you') : m.name)),
                if (_mode != 'Equal')
                  SizedBox(
                    width: 110,
                    child: TextField(
                      controller: _values[m.id],
                      enabled: _included.contains(m.id),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters,
                      decoration: InputDecoration(labelText: _mode == 'Percent' ? '%' : (_mode == 'Shares' ? tr('grp_mode_shares') : tr('grp_amount'))),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _saving ? null : _save, child: Text(tr('grp_save_expense'))),
        ],
      ),
    );
  }
}
