import 'package:flutter/material.dart';

import '../../core/fees/fee_plan.dart';
import '../../core/fees/fee_store.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'fee_forms.dart';

/// One student in a fee plan: each fee with its status, the payments, and waivers and refunds.
class StudentFeesScreen extends StatefulWidget {
  const StudentFeesScreen({super.key, required this.planId, required this.studentId});

  final String planId;
  final String studentId;

  @override
  State<StudentFeesScreen> createState() => _StudentFeesScreenState();
}

class _StudentFeesScreenState extends State<StudentFeesScreen> {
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
        if (p.id == widget.planId) found = p;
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

  void _applied(FeePlan? updated) {
    if (updated != null && mounted) setState(() => _plan = updated);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final plan = _plan;
    final student = plan?.studentById(widget.studentId);
    final today = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(student?.name ?? 'Student')),
      floatingActionButton: plan == null || student == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () async => _applied(await FeeFlows.recordPayment(context, plan.id, student)),
              icon: const Icon(Icons.payments_outlined),
              label: const Text('Record payment'),
            ),
      body: !_loaded
          ? const LoadingBox()
          : _error != null
          ? ErrorState(error: _error!, onRetry: _reload)
          : plan == null || student == null
          ? const EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Student not found',
              message: 'It may have been deleted on this device.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                _SummaryCard(plan: plan, studentId: student.id, today: today),
                const SizedBox(height: 16),
                SectionTitle('Fees'),
                const SizedBox(height: 8),
                if (plan.items.where((i) => i.studentId == student.id).isEmpty)
                  MonovaCard(
                    padding: const EdgeInsets.all(14),
                    child: Text('No fees yet. Add one from the fee plan page.', style: TextStyle(color: c.muted)),
                  ),
                for (final item in plan.items.where((i) => i.studentId == student.id))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _FeeTile(
                      plan: plan,
                      item: item,
                      today: today,
                      onWaive: () async => _applied(await FeeFlows.adjust(context, plan.id, item, kind: FeeAdjustmentKind.waiver)),
                      onDiscount: () async => _applied(await FeeFlows.adjust(context, plan.id, item, kind: FeeAdjustmentKind.discount)),
                    ),
                  ),
                const SizedBox(height: 8),
                SectionTitle('Payments'),
                const SizedBox(height: 8),
                if (plan.payments.where((p) => p.studentId == student.id).isEmpty)
                  MonovaCard(
                    padding: const EdgeInsets.all(14),
                    child: Text('No payments yet.', style: TextStyle(color: c.muted)),
                  ),
                for (final p in plan.payments.where((p) => p.studentId == student.id))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _PaymentTile(
                      plan: plan,
                      payment: p,
                      onRefund: () async => _applied(await FeeFlows.refund(context, plan.id, p)),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.plan, required this.studentId, required this.today});

  final FeePlan plan;
  final String studentId;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final s = plan.summaryFor(studentId, today);
    return MonovaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Outstanding ${money(s.outstandingPaise / 100)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          const SizedBox(height: 6),
          Text(
            'Fees ${money(s.duePaise / 100)} · paid ${money(s.paidPaise / 100)}'
            '${s.overduePaise > 0 ? ' · overdue ${money(s.overduePaise / 100)}' : ''}'
            '${s.creditPaise > 0 ? ' · credit ${money(s.creditPaise / 100)}' : ''}',
            style: TextStyle(color: c.muted, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _FeeTile extends StatelessWidget {
  const _FeeTile({
    required this.plan,
    required this.item,
    required this.today,
    required this.onWaive,
    required this.onDiscount,
  });

  final FeePlan plan;
  final FeeItem item;
  final DateTime today;
  final VoidCallback onWaive;
  final VoidCallback onDiscount;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final status = plan.statusOf(item, today);
    final due = plan.dueOf(item);
    final paid = plan.paidByItem()[item.id] ?? 0;
    return MonovaCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          '${feeStatusLabel(status)} · due ${ymd(item.dueDate)}\n'
          'Fee ${money(due / 100)} · paid ${money(paid / 100)} · left ${money((due - paid) / 100)}',
          style: TextStyle(color: status == FeeStatus.overdue ? c.expense : c.muted, height: 1.4),
        ),
        isThreeLine: true,
        trailing: PopupMenuButton<String>(
          tooltip: 'Actions',
          onSelected: (v) => v == 'waive' ? onWaive() : onDiscount(),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'waive', child: Text('Waive part')),
            PopupMenuItem(value: 'discount', child: Text('Discount')),
          ],
        ),
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({required this.plan, required this.payment, required this.onRefund});

  final FeePlan plan;
  final FeePayment payment;
  final VoidCallback onRefund;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final refunded = plan.refundedFor(payment.id);
    return MonovaCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        title: Text('${money(payment.paise / 100)} from ${payment.payerName}', style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          '${ymd(payment.date)}${refunded > 0 ? ' · refunded ${money(refunded / 100)}' : ''}',
          style: TextStyle(color: c.muted),
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Actions',
          onSelected: (_) => onRefund(),
          itemBuilder: (_) => const [PopupMenuItem(value: 'refund', child: Text('Refund'))],
        ),
      ),
    );
  }
}
