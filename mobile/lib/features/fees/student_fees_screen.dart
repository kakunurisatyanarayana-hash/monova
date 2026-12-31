import '../desk/live_host.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/fees/fee_plan.dart';
import '../../core/fees/fee_store.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'fee_forms.dart';
import 'fee_setup_screen.dart';
import '../../core/i18n.dart';

/// One student in a fee plan: each fee with its status, the payments, and waivers and refunds.
class StudentFeesScreen extends StatefulWidget {
  const StudentFeesScreen({
    super.key,
    required this.planId,
    required this.studentId,
  });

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
      final plans = await inModule(context, FeeStore.loadPlans);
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
      if (mounted) {
        setState(() {
          _error = e;
          _loaded = true;
        });
      }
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
      appBar: AppBar(
        title: MonovaPageTitle(student?.name ?? tr('fee_student')),
      ),
      bottomNavigationBar: plan == null || student == null
          ? null
          : PageActionBar(
              onPressed: () async => _applied(
                await FeeFlows.recordPayment(context, plan.id, student),
              ),
              icon: const Icon(Icons.payments_outlined),
              label: Text(tr('fee_record_payment')),
            ),
      body: !_loaded
          ? const LoadingBox()
          : _error != null
          ? ErrorState(error: _error!, onRetry: _reload)
          : plan == null || student == null
          ? EmptyState(
              icon: Icons.search_off_rounded,
              title: tr('fee_student_not_found'),
              message: tr('fee_not_found_msg'),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                _SummaryCard(plan: plan, studentId: student.id, today: today),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SectionTitle(tr('fee_fees')),
                    TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: Text(tr('fee_add_fee')),
                      onPressed: () async => _applied(
                        await FeeFlows.addFee(context, plan.id, student),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (plan.items.where((i) => i.studentId == student.id).isEmpty)
                  MonovaCard(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      tr('fee_no_fees_short'),
                      style: TextStyle(color: c.muted),
                    ),
                  ),
                for (final item in plan.items.where(
                  (i) => i.studentId == student.id,
                ))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _FeeTile(
                      plan: plan,
                      item: item,
                      today: today,
                      onWaive: () async => _applied(
                        await FeeFlows.adjust(
                          context,
                          plan.id,
                          item,
                          maxPaise:
                              plan.dueOf(item) -
                              (plan.paidByItem()[item.id] ?? 0),
                          kind: FeeAdjustmentKind.waiver,
                        ),
                      ),
                      onDiscount: () async => _applied(
                        await FeeFlows.adjust(
                          context,
                          plan.id,
                          item,
                          maxPaise:
                              plan.dueOf(item) -
                              (plan.paidByItem()[item.id] ?? 0),
                          kind: FeeAdjustmentKind.discount,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                SectionTitle(tr('fee_payments')),
                const SizedBox(height: 8),
                if (plan.payments
                    .where((p) => p.studentId == student.id)
                    .isEmpty)
                  MonovaCard(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      tr('fee_no_payments'),
                      style: TextStyle(color: c.muted),
                    ),
                  ),
                for (final p in plan.payments.where(
                  (p) => p.studentId == student.id,
                ))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _PaymentTile(
                      plan: plan,
                      payment: p,
                      onRefund: () async => _applied(
                        await FeeFlows.refund(
                          context,
                          plan.id,
                          p,
                          maxPaise: p.paise - plan.refundedFor(p.id),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                SectionTitle(tr('fee_deposits')),
                const SizedBox(height: 4),
                Text(tr('fee_deposits_help'), style: TextStyle(color: c.muted)),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.add_rounded),
                  label: Text(tr('fee_add_deposit')),
                  onPressed: () async => _applied(
                    await FeeSetupFlows.addDeposit(
                      context,
                      plan.id,
                      plan,
                      studentId: student.id,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (plan.deposits
                    .where((d) => d.studentId == student.id)
                    .isEmpty)
                  MonovaCard(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      tr('fee_no_deposits_student'),
                      style: TextStyle(color: c.muted),
                    ),
                  ),
                for (final d in plan.deposits.where(
                  (d) => d.studentId == student.id,
                ))
                  DepositTile(
                    plan: plan,
                    deposit: d,
                    onDeduct: () async => _applied(
                      await FeeSetupFlows.deduct(context, plan.id, d),
                    ),
                    onRefund: () async => _applied(
                      await FeeSetupFlows.refund(context, plan.id, d),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.plan,
    required this.studentId,
    required this.today,
  });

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
          Text(
            trf('fee_outstanding', {'amount': money(s.outstandingPaise / 100)}),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          const SizedBox(height: 6),
          Text(
            '${trf('fee_summary_fees', {'due': money(s.duePaise / 100), 'paid': money(s.paidPaise / 100)})}${s.overduePaise > 0 ? ' · ${trf('fee_overdue_part', {'amount': money(s.overduePaise / 100)})}' : ''}${s.creditPaise > 0 ? ' · ${trf('fee_credit_part', {'amount': money(s.creditPaise / 100)})}' : ''}',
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
    final reductions = [
      if (due != item.amountPaise)
        "${tr('trade_originalFee')} · ${money(item.amountPaise / 100)}",
      for (final change in plan.adjustments.where(
        (a) => a.feeItemId == item.id,
      ))
        "${tr(change.kind == FeeAdjustmentKind.discount ? 'fee_discount' : 'fee_waive_part')} · −${money(change.paise / 100)}",
    ];
    return MonovaCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        title: Text(
          feeItemLabel(item),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${reductions.isEmpty ? "" : "${reductions.join("\n")}\n"}${trf('fee_status_due', {'status': feeStatusLabel(status), 'date': dayLabel(item.dueDate)})}\n${trf('fee_line_summary', {'due': money(due / 100), 'paid': money(paid / 100), 'left': money((due - paid) / 100)})}',
          style: TextStyle(
            color: status == FeeStatus.overdue ? c.expense : c.muted,
            height: 1.4,
          ),
        ),
        isThreeLine: true,
        trailing: due <= paid
            ? null
            : PopupMenuButton<String>(
                tooltip: tr('fee_actions'),
                onSelected: (v) => v == 'waive' ? onWaive() : onDiscount(),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'waive',
                    child: Text(tr('fee_waive_part')),
                  ),
                  PopupMenuItem(
                    value: 'discount',
                    child: Text(tr('fee_discount')),
                  ),
                ],
              ),
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({
    required this.plan,
    required this.payment,
    required this.onRefund,
  });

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
        title: Text(
          trf('fee_payment_from', {
            'amount': money(payment.paise / 100),
            'payer': payment.payerName,
          }),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${dayLabel(payment.date)}${refunded > 0 ? ' · ${trf('fee_refunded_part', {'amount': money(refunded / 100)})}' : ''}',
          style: TextStyle(color: c.muted),
        ),
        trailing: refunded >= payment.paise
            ? null
            : PopupMenuButton<String>(
                tooltip: tr('fee_actions'),
                onSelected: (_) => onRefund(),
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'refund', child: Text(tr('fee_refund'))),
                ],
              ),
      ),
    );
  }
}
