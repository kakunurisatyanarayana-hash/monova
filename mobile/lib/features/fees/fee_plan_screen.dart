import '../desk/live_host.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/fees/fee_plan.dart';
import '../../core/fees/fee_store.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'fee_forms.dart';
import 'fee_setup_screen.dart';
import 'fee_totals.dart';
import '../../core/i18n.dart';

/// One fee plan: its students, what each still owes, and the actions for each student.
class FeePlanScreen extends StatefulWidget {
  const FeePlanScreen({super.key, required this.id});

  final String id;

  @override
  State<FeePlanScreen> createState() => _FeePlanScreenState();
}

class _FeePlanScreenState extends State<FeePlanScreen> {
  FeePlan? _plan;
  String? group, section;
  void selectGroup(String? value) {
    group = value;
    section = null;
  }

  String query = '';
  bool overdueOnly = false;
  DateTime date = DateTime.now();

  bool _loaded = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final plans = await inModule(context, FeeStore.loadPlans);
      FeePlan? found;
      for (final p in plans) {
        if (p.id == widget.id) found = p;
      }
      if (mounted) {
        setState(() {
          _plan = found;
          _loaded = true;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loaded = true;
        });
      }
    }
  }

  /// Replaces the shown plan with the one a flow saved.
  void _applied(FeePlan? updated) {
    if (updated != null && mounted) {
      setState(() {
        _plan = updated;
        if (!updated.students.any((s) => s.groupKey == group)) {
          selectGroup(null);
        }
        if (!updated.students.any((s) => s.belongsTo(group, section))) {
          section = null;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    final today = DateTime.now();
    final classes = {
      for (final s in plan?.students ?? const <FeeStudent>[])
        s.groupKey: s.group,
    };
    final sections = {
      for (final s in plan?.students ?? const <FeeStudent>[])
        if (s.groupKey == group) s.sectionKey: s.section,
    };
    final students =
        plan?.students.where((s) => s.belongsTo(group, section)).toList() ??
        <FeeStudent>[];
    final ids = students.map((s) => s.id).toSet();
    final summaries =
        plan?.summariesFor(today) ?? <String, FeeStudentSummary>{};
    summaries.removeWhere((id, _) => !ids.contains(id));
    final totals = FeeTotals(summaries.values);
    final payments =
        plan?.payments.where((p) => ids.contains(p.studentId)).toList() ??
        <FeePayment>[];
    final paymentIds = payments.map((p) => p.id).toSet();
    final received = payments
        .where((p) => DateUtils.isSameDay(date, p.date))
        .fold<int>(0, (v, p) => v + p.paise);
    final refunds =
        plan?.refunds
            .where(
              (r) =>
                  paymentIds.contains(r.paymentId) &&
                  DateUtils.isSameDay(date, r.at.toLocal()),
            )
            .fold<int>(0, (v, r) => v + r.paise) ??
        0;
    final visible = students
        .where(
          (s) =>
              (!overdueOnly || summaries[s.id]!.overduePaise > 0) &&
              s.displayName.toLowerCase().contains(query),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(plan?.name ?? tr('fee_title_plan')),
        actions: [
          IconButton(
            tooltip: tr('fee_setup_tooltip'),
            icon: const Icon(Icons.tune_rounded),
            onPressed: plan == null
                ? null
                : () async {
                    await context.push('/fees/${plan.id}/setup');
                    if (mounted) await _reload();
                  },
          ),
        ],
      ),
      bottomNavigationBar: plan == null || plan.students.isEmpty
          ? null
          : PageActionBar(
              onPressed: () async => _applied(
                await FeeFlows.addStudent(
                  context,
                  plan.id,
                  schedules:plan.schedules,
                  group: classes[group] ?? '',
                  section: sections[section] ?? '',
                ),
              ),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: Text(tr('fee_add_student')),
            ),
      body: !_loaded
          ? const LoadingBox()
          : _error != null
          ? ErrorState(error: _error!, onRetry: _reload)
          : plan == null
          ? EmptyState(
              icon: Icons.search_off_rounded,
              title: tr('fee_plan_not_found'),
              message: tr('fee_not_found_msg'),
            )
          : plan.students.isEmpty
          ? EmptyState(
              icon: Icons.person_add_alt_1_rounded,
              title: tr('fee_no_students_title'),
              message: tr('fee_no_students_msg'),
              actionLabel: tr('fee_add_student'),
              onAction: () async => _applied(
                await FeeFlows.addStudent(
                  context,
                  plan.id,
                  schedules:plan.schedules,
                  group: classes[group] ?? '',
                  section: sections[section] ?? '',
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                Wrap(
                  spacing: 6,
                  children: [
                    ChoiceChip(
                      label: Text(tr('trade_allClasses')),
                      selected: group == null,
                      onSelected: (_) => setState(() => selectGroup(null)),
                    ),
                    for (final entry in classes.entries)
                      ChoiceChip(
                        label: Text(
                          entry.key.isEmpty
                              ? tr('fin_tools_no_group')
                              : entry.value,
                        ),
                        selected: group == entry.key,
                        onSelected: (v) =>
                            setState(() => selectGroup(v ? entry.key : null)),
                      ),
                  ],
                ),
                if (sections.keys.any((key) => key.isNotEmpty))
                  Wrap(
                    spacing: 6,
                    children: [
                      ChoiceChip(
                        label: Text(tr('trade_allSections')),
                        selected: section == null,
                        onSelected: (_) => setState(() => section = null),
                      ),
                      for (final entry in sections.entries)
                        ChoiceChip(
                          label: Text(
                            entry.key.isEmpty
                                ? tr('trade_noSection')
                                : entry.value,
                          ),
                          selected: section == entry.key,
                          onSelected: (v) =>
                              setState(() => section = v ? entry.key : null),
                        ),
                    ],
                  ),
                const SizedBox(height: 10),
                MonovaCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        currentLang == AppLang.en && students.length == 1
                            ? '1 student'
                            : students.length == 1
                            ? "1 ${tr('fee_student')}"
                            : "${students.length} ${tr('fee_students')}",
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      FeeTotalsView(totals),
                      if (group != null && plan.schedules.isNotEmpty)
                        TextButton.icon(
                          icon: const Icon(Icons.playlist_add_check),
                          label: Text(tr('fee_assign_title')),
                          onPressed: () async => _applied(
                            await FeeSetupFlows.assign(
                              context,
                              plan,
                              selected: ids,
                            ),
                          ),
                        ),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text(
                          "${tr('trade_net')}  ${money((received - refunds) / 100)}",
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(dayLabel(date)),
                        children: [
                          TextButton.icon(
                            icon: const Icon(Icons.calendar_today_outlined),
                            label: Text(tr('fee_date')),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: date,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (picked != null && mounted) {
                                setState(() => date = picked);
                              }
                            },
                          ),
                          Text(
                            '${tr('fee_payments')}  ${money(received / 100)}',
                          ),
                          Text(
                            '${tr('actv_refunds')}  ${money(refunds / 100)}',
                          ),
                          Text(tr('trade_exclude')),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  decoration: InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    label: MonovaFieldLabel(tr('trade_find')),
                  ),
                  onChanged: (s) =>
                      setState(() => query = s.trim().toLowerCase()),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilterChip(
                    label: Text(tr('fee_overdue')),
                    selected: overdueOnly,
                    onSelected: (v) => setState(() => overdueOnly = v),
                  ),
                ),
                if (visible.isEmpty) Text(tr('trade_none')),
                for (final s in visible)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _StudentTile(
                      summary: summaries[s.id]!,
                      onEdit: () async => _applied(
                        await FeeFlows.addStudent(context, plan.id, initial: s),
                      ),
                      student: s,

                      onAddFee: () async =>
                          _applied(await FeeFlows.addFee(context, plan.id, s)),
                      onPay: () async => _applied(
                        await FeeFlows.recordPayment(context, plan.id, s),
                      ),
                      onOpen: () async {
                        await context.push('/fees/${plan.id}/student/${s.id}');
                        if (mounted) await _reload();
                      },
                    ),
                  ),
              ],
            ),
    );
  }
}

class _StudentTile extends StatelessWidget {
  const _StudentTile({
    required this.summary,
    required this.onEdit,
    required this.student,

    required this.onAddFee,
    required this.onPay,
    required this.onOpen,
  });

  final FeeStudentSummary summary;
  final VoidCallback onEdit;
  final FeeStudent student;

  final VoidCallback onAddFee;
  final VoidCallback onPay;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final s = summary;
    return MonovaCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        onTap: onOpen,
        title: Text(
          student.displayName,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${trf('fee_outstanding', {'amount': money(s.outstandingPaise / 100)})}${s.overduePaise > 0 ? ' · ${trf('fee_overdue_part', {'amount': money(s.overduePaise / 100)})}' : ''}${s.creditPaise > 0 ? ' · ${trf('fee_credit_part', {'amount': money(s.creditPaise / 100)})}' : ''}',
          style: TextStyle(color: s.overduePaise > 0 ? c.expense : c.muted),
        ),
        trailing: PopupMenuButton<String>(
          tooltip: tr('fee_actions'),
          onSelected: (v) => v == 'edit'
              ? onEdit()
              : v == 'fee'
              ? onAddFee()
              : onPay(),
          itemBuilder: (_) => [
            PopupMenuItem(value: 'edit', child: Text(tr('trade_edit'))),
            PopupMenuItem(value: 'fee', child: Text(tr('fee_add_fee'))),
            PopupMenuItem(value: 'pay', child: Text(tr('fee_record_payment'))),
          ],
        ),
      ),
    );
  }
}
