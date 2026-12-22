import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/fees/fee_plan.dart';
import '../../core/fees/fee_store.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'fee_forms.dart';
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
  bool _loaded = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final plans = await FeeStore.loadPlans();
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
    if (updated != null && mounted) setState(() => _plan = updated);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final plan = _plan;
    final today = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(plan?.name ?? tr('fee_title_plan')),
        actions: [
          IconButton(
            tooltip: tr('fee_setup_tooltip'),
            icon: const Icon(Icons.tune_rounded),
            onPressed: plan == null
                ? null
                : () => context.push('/fees/${plan.id}/setup'),
          ),
        ],
      ),
      floatingActionButton: plan == null || plan.students.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () async =>
                  _applied(await FeeFlows.addStudent(context, plan.id)),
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
              onAction: () async =>
                  _applied(await FeeFlows.addStudent(context, plan.id)),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                MonovaCard(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    trf('fee_outstanding_all', {
                      'amount': money(
                        plan.students.fold<int>(
                              0,
                              (s, st) =>
                                  s +
                                  plan
                                      .summaryFor(st.id, today)
                                      .outstandingPaise,
                            ) /
                            100,
                      ),
                    }),
                    style: TextStyle(color: c.muted),
                  ),
                ),
                const SizedBox(height: 10),
                for (final s in plan.students)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _StudentTile(
                      plan: plan,
                      student: s,
                      today: today,
                      onAddFee: () async =>
                          _applied(await FeeFlows.addFee(context, plan.id, s)),
                      onPay: () async => _applied(
                        await FeeFlows.recordPayment(context, plan.id, s),
                      ),
                      onOpen: () =>
                          context.push('/fees/${plan.id}/student/${s.id}'),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _StudentTile extends StatelessWidget {
  const _StudentTile({
    required this.plan,
    required this.student,
    required this.today,
    required this.onAddFee,
    required this.onPay,
    required this.onOpen,
  });

  final FeePlan plan;
  final FeeStudent student;
  final DateTime today;
  final VoidCallback onAddFee;
  final VoidCallback onPay;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final s = plan.summaryFor(student.id, today);
    return MonovaCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        onTap: onOpen,
        title: Text(
          student.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${trf('fee_outstanding', {'amount': money(s.outstandingPaise / 100)})}${s.overduePaise > 0 ? ' · ${trf('fee_overdue_part', {'amount': money(s.overduePaise / 100)})}' : ''}${s.creditPaise > 0 ? ' · ${trf('fee_credit_part', {'amount': money(s.creditPaise / 100)})}' : ''}',
          style: TextStyle(color: s.overduePaise > 0 ? c.expense : c.muted),
        ),
        trailing: PopupMenuButton<String>(
          tooltip: tr('fee_actions'),
          onSelected: (v) => v == 'fee' ? onAddFee() : onPay(),
          itemBuilder: (_) => [
            PopupMenuItem(value: 'fee', child: Text(tr('fee_add_fee'))),
            PopupMenuItem(value: 'pay', child: Text(tr('fee_record_payment'))),
          ],
        ),
      ),
    );
  }
}
