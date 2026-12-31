import 'package:monova_app/core/input_rules.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/contacts_picker.dart';
import '../../core/bill_store.dart';
import '../../core/groups_store.dart';
import '../tools/contact_picker_sheet.dart';
import '../../core/profile_store.dart';
import '../../core/share_text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../core/i18n.dart';

/// Groups kept on this device: people, shared expenses, balances and who pays whom.
/// Used by the offline build, where nothing is stored on a server.
class LocalGroupsScreen extends StatefulWidget {
  const LocalGroupsScreen({super.key});

  @override
  State<LocalGroupsScreen> createState() => _LocalGroupsScreenState();
}

class _LocalGroupsScreenState extends State<LocalGroupsScreen> {
  List<LocalGroup> _groups = [];
  bool _loaded = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final groups = await GroupStore.load();
      if (mounted) {
        setState(() {
        _groups = groups;
        _loaded = true;
      });
      }
    } catch (e) {
      debugPrint('Group load failed: $e');
      if (mounted) {
        setState(() {
        _error = e;
        _loaded = true;
      });
      }
    }
  }

  Future<void> _create() async {
    final group = await FormSheet.show<LocalGroup>(context, title: tr('grp_new_group'), child: const _GroupForm());
    if (group == null) return;
    final updated = [..._groups, group]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    setState(() => _groups = updated);
    await GroupStore.save(updated);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(tr('nav_groups')),
        actions: [
          if (_groups.isNotEmpty) Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _loaded && _error == null ? _create : null,
              icon: const Icon(Icons.group_add_rounded, size: 18),
              label: Text(tr('grp_new_group')),
            ),
          ),
        ],
      ),
      body: !_loaded
          ? const LoadingBox()
          : _error != null
              ? EmptyState(
                  icon: Icons.groups_rounded,
                  title: tr('grp_local_open_err_title'),
                  message: tr('grp_local_open_err_msg'),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                  children: [
                    Text(
                      tr('grp_local_intro'),
                      style: TextStyle(color: c.muted, height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    if (_groups.isEmpty)
                      EmptyState(
                        icon: Icons.groups_rounded,
                        title: tr('grp_local_none_title'),
                        message: tr('grp_local_none_msg'),
                        actionLabel: tr('grp_create_a_group'),
                        onAction: _create,
                      )
                    else
                      for (final g in _groups) ...[
                        _GroupTile(
                          group: g,
                          onTap: () async {
                            await context.push('/groups/${g.id}');
                            await _reload();
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
                  ],
                ),
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({required this.group, required this.onTap});

  final LocalGroup group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final payments = group.settlements.length;
    return MonovaCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(gradient: c.aurora, borderRadius: BorderRadius.circular(14)),
            child: Icon(Icons.groups_rounded, color: c.onAccent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(group.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 2),
                Text(
                  '${trf('grp_people_count', {'n': group.members.length})} · ${trf('grp_local_expenses_count', {'n': group.expenses.length})} · '
                  '${payments == 0 ? tr('grp_settled') : (payments == 1 ? tr('grp_local_to_settle_one') : trf('grp_local_to_settle_many', {'n': payments}))}',
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: c.muted),
        ],
      ),
    );
  }
}

class _GroupForm extends StatefulWidget {
  const _GroupForm();

  @override
  State<_GroupForm> createState() => _GroupFormState();
}

class _GroupFormState extends State<_GroupForm> {
  final _name = TextEditingController();
  final _people = TextEditingController();
  List<String> _known = [];

  /// Adds a name from an earlier group to the people list, if it is not there yet.
  void _addSuggested(String name) {
    final names = _people.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (!names.contains(name)) names.add(name);
    setState(() => _people.text = names.join(', '));
  }

  /// Adds people picked from the phone's contacts to the list, separated by commas.
  Future<void> _pickFromContacts() async {
    final List<PickedContact> contacts;
    try {
      contacts = await loadContacts();
    } on ContactsException catch (e) {
      if (!mounted) { return; }
      await showContactsProblem(context, e.message);
      return;
    } catch (e) {
      if (!mounted) { return; }
      await showContactsProblem(context, trf('grp_local_contacts_err', {'err': e}));
      return;
    }
    if (!mounted) return;
    final picked = await FormSheet.show<List<PickedContact>>(
      context,
      title: tr('grp_local_pick_people'),
      child: ContactPickerSheet(contacts: contacts),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    final names = _people.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    for (final p in picked) {
      if (!names.contains(p.name)) names.add(p.name);
    }
    setState(() => _people.text = names.join(', '));
  }

  @override
  void initState() {
    super.initState();
    // Names used in earlier groups can be tapped instead of typed.
    GroupStore.load().then((groups) {
      final names = <String>{for (final g in groups) for (final m in g.members) m.name}.toList()..sort();
      if (mounted) setState(() => _known = names);
    });
    // You are added first, so the group always includes you.
    loadProfile().then((p) {
      if (p != null && mounted && _people.text.trim().isEmpty) _people.text = p.name;
    });
  }
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _people.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final names = _people.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toSet().toList();
    if (name.isEmpty) {
      setState(() => _error = tr('grp_local_err_name'));
      return;
    }
    if (names.length < 2) {
      setState(() => _error = tr('grp_local_err_people'));
      return;
    }
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final members = [for (var i = 0; i < names.length; i++) GroupMember(id: '${stamp}_$i', name: names[i])];
    Navigator.of(context).pop(LocalGroup(id: '$stamp', name: name, members: members, expenses: const [], meId: members.first.id));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), textInputAction: TextInputAction.next, 
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: tr('grp_local_group_name'), hintText: tr('grp_local_name_hint')),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: _pickFromContacts, icon: const Icon(Icons.contacts_rounded, size: 18), label: Text(tr('grp_local_pick_contacts'))),
        const SizedBox(height: 8),
        if (_known.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final n in _known) ActionChip(label: Text(n), avatar: const Icon(Icons.person_outline_rounded, size: 16), onPressed: () => _addSuggested(n)),
            ],
          ),
          const SizedBox(height: 10),
        ],
        TextField(onChanged: (_) => _clearError(), 
          controller: _people,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: tr('grp_local_people'),
            hintText: tr('hm_people_hint'),
            helperText: tr('grp_local_people_help'),
            alignLabelWithHint: true,
          ),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 16),
        FilledButton(onPressed: _save, child: Text(tr('grp_create_btn'))),
      ],
    );
  }
}

class LocalGroupDetailScreen extends StatefulWidget {
  const LocalGroupDetailScreen({super.key, required this.id});

  final String id;

  @override
  State<LocalGroupDetailScreen> createState() => _LocalGroupDetailScreenState();
}

class _LocalGroupDetailScreenState extends State<LocalGroupDetailScreen> {
  LocalGroup? _group;
  /// Split bills that belong to this group.
  List<SavedBill> _bills = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    GroupStore.load().then((groups) {
      if (!mounted) return;
      setState(() {
        final matches = groups.where((g) => g.id == widget.id).toList();
        _group = matches.isEmpty ? null : matches.first;
        BillStore.load().then((all) {
          if (mounted) setState(() => _bills = all.where((b) => b.groupId == widget.id).toList());
        });
        _loaded = true;
      });
    });
  }

  Future<void> _saveGroup(LocalGroup updated) async {
    setState(() => _group = updated);
    final all = await GroupStore.load();
    await GroupStore.save([for (final g in all) g.id == updated.id ? updated : g]);
  }

  /// Sends a reminder to someone who owes you, through the phone's share sheet. Nothing is sent automatically.
  Future<void> _remind(LocalGroup group, ({String from, String to, int cents}) s) async {
    final text = trf('grp_local_remind_text', {'name': group.nameOf(s.from), 'amt': money(s.cents / 100), 'group': group.name});
    await shareText(text, subject: group.name);
  }

  /// One line for the group: what other people owe you, and what you owe them.
  String _owedSummary(LocalGroup g) {
    final me = g.myId;
    final owedToMe = g.settlements.where((s) => s.to == me).fold<int>(0, (t, s) => t + s.cents);
    final iOwe = g.settlements.where((s) => s.from == me).fold<int>(0, (t, s) => t + s.cents);
    return trf('grp_local_owed_summary', {'owed': money(owedToMe / 100), 'owe': money(iOwe / 100)});
  }

  Future<void> _addExpense() async {
    final group = _group;
    if (group == null) return;
    final expense = await FormSheet.show<GroupExpense>(
      context,
      title: tr('grp_local_add_expense_title'),
      child: _ExpenseForm(members: group.members),
    );
    if (expense == null) return;
    await _saveGroup(group.copyWith(expenses: [expense, ...group.expenses]));
  }

  Future<void> _deleteExpense(GroupExpense e) async {
    final group = _group;
    if (group == null) return;
    if (!await confirmAction(context, title: tr('del_expense_q'), body: tr('plans_delete_body'), action: tr('common_delete'))) return;
    await _saveGroup(group.copyWith(expenses: group.expenses.where((x) => x.id != e.id).toList()));
  }

  Future<void> _editExpense(GroupExpense e) async {
    final group = _group;
    if (group == null) return;
    final updated = await FormSheet.show<GroupExpense>(
      context,
      title: tr('grp_local_edit_expense'),
      child: _ExpenseForm(members: group.members, initial: e),
    );
    if (updated == null) return;
    await _saveGroup(group.copyWith(expenses: [for (final x in group.expenses) x.id == e.id ? updated : x]));
  }

  /// Records that [from] has paid [to] the amount shown, which moves the balances towards zero.
  Future<void> _recordSettlement(({String from, String to, int cents}) s) async {
    final group = _group;
    if (group == null) return;
    final formKey = GlobalKey<FormState>();
    var paid = s.cents;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(tr('grp_local_record_payment')),
        content: Form(
          key: formKey,
          child: TextFormField(
            initialValue: (s.cents / 100).toStringAsFixed(2),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: amountFormatters,
            decoration: InputDecoration(labelText: tr('grp_local_amount_paid'), helperText: trf('grp_local_outstanding', {'amt': money(s.cents / 100)})),
            validator: (value) {
              final amount = double.tryParse(value ?? '');
              if (amount == null || !amount.isFinite || amount <= 0 || amount > s.cents / 100) {
                return tr('grp_local_err_payment_range');
              }
              paid = (amount * 100).round();
              return paid > 0 ? null : tr('grp_local_err_min');
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: Text(tr('common_cancel'))),
          FilledButton(onPressed: () {
            if (formKey.currentState!.validate()) Navigator.pop(dialog, true);
          }, child: Text(tr('grp_local_record_payment'))),
        ],
      ),
    );
    if (confirmed != true || !mounted || !identical(group, _group)) return;
    final payment = GroupPayment(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      from: s.from,
      to: s.to,
      cents: paid,
      createdAt: DateTime.now(),
    );
    await _saveGroup(group.copyWith(payments: [...group.payments, payment]));
  }

  /// Records every payment still needed, so the group is fully settled.
  Future<void> _settleAll() async {
    final group = _group;
    if (group == null || group.settlements.isEmpty) return;
    if (!await confirmAction(context, title: tr('grp_settle_all_q'), body: tr('plans_delete_body'), action: tr('grp_local_record_payment'))) return;
    final now = DateTime.now().microsecondsSinceEpoch;
    final added = [
      for (var i = 0; i < group.settlements.length; i++)
        GroupPayment(
          id: '${now}_$i',
          from: group.settlements[i].from,
          to: group.settlements[i].to,
          cents: group.settlements[i].cents,
          createdAt: DateTime.now(),
        ),
    ];
    await _saveGroup(group.copyWith(payments: [...group.payments, ...added]));
  }

  Future<void> _shareGroup() async {
    final group = _group;
    if (group == null) return;
    final total = group.expenses.fold<int>(0, (sum, e) => sum + e.cents);
    final lines = <String>[
      group.name,
      trf('grp_local_total_spent', {'amt': money(total / 100)}),
      for (final m in group.members) '${m.name}: ${_balanceText(group.netByMember[m.id] ?? 0)}',
      group.settlements.isEmpty ? tr('grp_everyone_settled') : tr('grp_local_who_pays_colon'),
      for (final s in group.settlements) trf('grp_local_pays_line', {'from': group.nameOf(s.from), 'to': group.nameOf(s.to), 'amt': money(s.cents / 100)}),
    ];
    await shareText(lines.join('\n'), subject: group.name);
  }
  /// Adds one person to the group. Existing expenses keep their shares; the new person starts with a clean balance.
  Future<void> _addMember() async {
    final group = _group;
    if (group == null) return;
    final name = await FormSheet.show<String>(context, title: tr('grp_add_person'), child: const _PersonNameForm());
    if (name == null || name.isEmpty) return;
    final id = '${DateTime.now().microsecondsSinceEpoch}_m';
    await _saveGroup(group.copyWith(members: [...group.members, GroupMember(id: id, name: name)]));
  }

  Future<void> _deleteGroup() async {
    final group = _group;
    if (group == null) return;
    final unsettled = group.settlements.isNotEmpty;
    // 'settle' records every payment first, then deletes; 'delete' deletes as it is.
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('grp_local_delete_q')),
        content: Text(
          unsettled
              ? trf('grp_local_delete_unsettled', {'name': group.name, 'n': group.settlements.length})
              : trf('grp_local_delete_settled', {'name': group.name}),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('common_cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.monova.expense),
            onPressed: () => Navigator.pop(ctx, unsettled ? 'settle' : 'delete'),
            child: Text(unsettled ? tr('grp_local_settle_delete') : tr('common_delete')),
          ),
        ],
      ),
    );
    if (choice == null) return;
    if (choice == 'settle') {
      await _settleAll();
    }
    final all = await GroupStore.load();
    await GroupStore.save(all.where((g) => g.id != group.id).toList());
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final group = _group;
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(group?.name ?? tr('grp_group')),
        actions: [
          if (group != null)
            IconButton(tooltip: tr('grp_local_share_balances'), icon: const Icon(Icons.share_rounded), onPressed: _shareGroup),
            IconButton(tooltip: tr('grp_local_delete_group'), icon: Icon(Icons.delete_outline_rounded, color: c.expense), onPressed: _deleteGroup),
        ],
      ),
      bottomNavigationBar: group == null
          ? null
          : PageActionBar(
              onPressed: _addExpense,
              icon: const Icon(Icons.add_rounded),
              label: Text(tr('grp_local_add_expense')),
            ),
      body: !_loaded
          ? const LoadingBox()
          : group == null
              ? EmptyState(icon: Icons.groups_rounded, title: tr('grp_local_not_found'), message: tr('grp_may_be_deleted'))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    MonovaCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('grp_local_balances'), style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text(
                            trf('grp_local_total_spent', {'amt': money((group.expenses.fold<int>(0, (sum, e) => sum + e.cents) + _bills.fold<int>(0, (sum, b) => sum + b.totalCents)) / 100)}),
                            style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                          const SizedBox(height: 10),
                          if (group.expenses.isEmpty)
                            Text(tr('grp_local_add_expense_hint'), style: TextStyle(color: c.muted)),
                          for (final m in group.members)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Row(
                                children: [
                                  Expanded(child: Text(m.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                                  Text(
                                    _balanceText(group.netByMember[m.id] ?? 0),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: (group.netByMember[m.id] ?? 0) >= 0 ? c.income : c.expense,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: _addMember,
                              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                              label: Text(tr('grp_add_person')),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    MonovaCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('grp_who_pays_whom'), style: Theme.of(context).textTheme.titleMedium),
                          Text(_owedSummary(group), style: TextStyle(color: c.muted, fontSize: 12)),
                          const SizedBox(height: 10),
                          if (group.settlements.isEmpty)
                            Text(group.expenses.isEmpty ? tr('grp_local_nothing_to_settle') : tr('grp_everyone_settled'), style: TextStyle(color: c.muted))
                          else ...[
                            for (final s in group.settlements)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Row(
                                  children: [
                                    Expanded(child: Text(trf('grp_local_pays_line', {'from': group.nameOf(s.from), 'to': group.nameOf(s.to), 'amt': money(s.cents / 100)}))),
                                    if (s.to == group.myId) TextButton(onPressed: () => _remind(group, s), child: Text(tr('grp_local_remind'))),
                                    TextButton(onPressed: () => _recordSettlement(s), child: Text(s.from == group.myId ? tr('grp_local_i_paid') : tr('grp_local_they_paid'))),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 6),
                            FilledButton.icon(
                              onPressed: _settleAll,
                              icon: const Icon(Icons.done_all_rounded, size: 18),
                              label: Text(tr('grp_local_settle_all')),
                            ),
                          ],
                          if (group.payments.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Text(tr('grp_local_payments_recorded'), style: TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w700)),
                            for (final p in group.payments)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 3),
                                child: Text(
                                  trf('grp_local_paid_line', {'day': dayShort(p.createdAt), 'from': group.nameOf(p.from), 'to': group.nameOf(p.to), 'amt': money(p.cents / 100)}),
                                  style: TextStyle(color: c.muted, fontSize: 12),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(tr('grp_local_split_bills'), style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    if (_bills.isEmpty)
                      Text(tr('grp_local_split_bills_none'), style: TextStyle(color: c.muted))
                    else
                      for (final b in _bills) ...[
                        MonovaCard(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(b.title.isEmpty ? tr('grp_local_split_bill') : b.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 2),
                                    Text(trf('grp_paid_by_when', {'names': b.payer, 'when': trf('grp_people_count', {'n': b.people.length})}), style: TextStyle(color: c.muted, fontSize: 12)),
                                  ],
                                ),
                              ),
                              Text(money(b.totalCents / 100), style: const TextStyle(fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    const SizedBox(height: 16),
                    Text(tr('grp_expenses'), style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    if (group.expenses.isEmpty)
                      Text(tr('grp_local_no_expenses'), style: TextStyle(color: c.muted))
                    else
                      for (final e in group.expenses) ...[
                        MonovaCard(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(e.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 2),
                                    Text(
                                      trf('grp_local_expense_line', {'amt': money(e.cents / 100), 'name': group.nameOf(e.paidBy), 'n': e.shares.length}),
                                      style: TextStyle(color: c.muted, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: tr('grp_local_edit_expense'),
                                icon: Icon(Icons.edit_outlined, color: c.accentStart),
                                onPressed: () => _editExpense(e),
                              ),
                              IconButton(
                                tooltip: tr('grp_local_delete_expense'),
                                icon: Icon(Icons.delete_outline_rounded, color: c.expense),
                                onPressed: () => _deleteExpense(e),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                      onPressed: _deleteGroup,
                      icon: Icon(Icons.delete_outline_rounded, color: c.expense),
                      label: Text(tr('grp_local_delete_this_group'), style: TextStyle(color: c.expense)),
                    ),
                  ],
                ),
    );
  }

  String _balanceText(int cents) {
    if (cents == 0) return tr('grp_settled');
    return cents > 0 ? trf('grp_local_bal_owed', {'amt': money(cents / 100)}) : trf('grp_local_bal_owes', {'amt': money(-cents / 100)});
  }
}

/// Asks for one person's name.
class _PersonNameForm extends StatefulWidget {
  const _PersonNameForm();

  @override
  State<_PersonNameForm> createState() => _PersonNameFormState();
}

class _PersonNameFormState extends State<_PersonNameForm> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(textInputAction: TextInputAction.next, 
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: tr('grp_name')),
          onSubmitted: (_) => Navigator.of(context).pop(_name.text.trim()),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_name.text.trim()),
          child: Text(tr('grp_local_add_to_group')),
        ),
      ],
    );
  }
}

class _ExpenseForm extends StatefulWidget {
  const _ExpenseForm({required this.members, this.initial});

  final List<GroupMember> members;

  /// The expense being edited, if any. Its id and date are kept.
  final GroupExpense? initial;

  @override
  State<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<_ExpenseForm> {
  late final _title = TextEditingController(text: widget.initial?.title ?? '');
  late final _amount = TextEditingController(
    text: widget.initial == null ? '' : (widget.initial!.cents / 100).toStringAsFixed(2),
  );
  late String _paidBy = widget.initial?.paidBy ?? widget.members.first.id;
  late final Set<String> _among = widget.initial == null
      ? {for (final m in widget.members) m.id}
      : {for (final m in widget.members) if (widget.initial!.shares.containsKey(m.id)) m.id};
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    final amount = double.tryParse(_amount.text.replaceAll(',', '').trim());
    if (title.isEmpty) {
      setState(() => _error = tr('grp_local_err_describe'));
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _error = tr('grp_local_err_amount'));
      return;
    }
    if (_among.isEmpty) {
      setState(() => _error = tr('grp_local_err_tick'));
      return;
    }
    final cents = (amount * 100).round();
    final ids = [for (final m in widget.members) if (_among.contains(m.id)) m.id];
    Navigator.of(context).pop(GroupExpense(
      id: widget.initial?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      cents: cents,
      paidBy: _paidBy,
      shares: equalShares(cents, ids),
      createdAt: widget.initial?.createdAt ?? DateTime.now(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), textInputAction: TextInputAction.next, 
          controller: _title,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: tr('grp_what_for')),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), textInputAction: TextInputAction.next, 
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters,
          decoration: InputDecoration(labelText: tr('grp_amount'), prefixText: '₹ '),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          isExpanded: true,
          isDense: false,
          itemHeight: null,
          initialValue: _paidBy,
          decoration: InputDecoration(labelText: tr('grp_local_who_paid')),
          menuMaxHeight: 260,
          items: [for (final m in widget.members) DropdownMenuItem(value: m.id, child: Text(m.name))],
          onChanged: (v) => setState(() => _paidBy = v ?? _paidBy),
        ),
        const SizedBox(height: 8),
        Text(tr('grp_local_shared_with'), style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
        for (final m in widget.members)
          CheckboxListTile(
            value: _among.contains(m.id),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(m.name),
            onChanged: (v) => setState(() => v == true ? _among.add(m.id) : _among.remove(m.id)),
          ),
        FormErrorLine(_error, gap: 8),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(tr('grp_save_expense'))),
        const SizedBox(height: 6),
        Text(tr('grp_local_equal_note'),
            textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 12)),
      ],
    );
  }
}
