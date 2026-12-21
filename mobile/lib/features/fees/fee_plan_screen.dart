import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/fees/fee_plan.dart';
import '../../core/fees/fee_store.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'fee_forms.dart';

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
      if (mounted) setState(() {
        _error = e;
        _loaded = true;
      });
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
      appBar: AppBar(title: MonovaPageTitle(plan?.name ?? 'Fee plan')),
      floatingActionButton: plan == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () async => _applied(await FeeFlows.addStudent(context, plan.id)),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Add student'),
            ),
      body: !_loaded
          ? const LoadingBox()
          : _error != null
          ? ErrorState(error: _error!, onRetry: _reload)
          : plan == null
          ? const EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Plan not found',
              message: 'It may have been deleted on this device.',
            )
          : plan.students.isEmpty
          ? EmptyState(
              icon: Icons.person_add_alt_1_rounded,
              title: 'No students yet',
              message: 'Add a student, then add their fees and record payments.',
              actionLabel: 'Add student',
              onAction: () async => _applied(await FeeFlows.addStudent(context, plan.id)),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                MonovaCard(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'Outstanding across students: '
                    '${money(plan.students.fold<int>(0, (s, st) => s + plan.summaryFor(st.id, today).outstandingPaise) / 100)}',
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
                      onAddFee: () async => _applied(await FeeFlows.addFee(context, plan.id, s)),
                      onPay: () async => _applied(await FeeFlows.recordPayment(context, plan.id, s)),
                      onOpen: () => context.push('/fees/${plan.id}/student/${s.id}'),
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
        title: Text(student.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          'Outstanding ${money(s.outstandingPaise / 100)}'
          '${s.overduePaise > 0 ? ' · overdue ${money(s.overduePaise / 100)}' : ''}'
          '${s.creditPaise > 0 ? ' · credit ${money(s.creditPaise / 100)}' : ''}',
          style: TextStyle(color: s.overduePaise > 0 ? c.expense : c.muted),
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Actions',
          onSelected: (v) => v == 'fee' ? onAddFee() : onPay(),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'fee', child: Text('Add fee')),
            PopupMenuItem(value: 'pay', child: Text('Record payment')),
          ],
        ),
      ),
    );
  }
}
