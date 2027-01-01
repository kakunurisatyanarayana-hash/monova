import '../desk/live_host.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/fees/fee_plan.dart';
import '../../core/fees/fee_store.dart';
import '../../core/fees/fee_structure.dart';
import '../../core/format.dart';
import '../../core/input_rules.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'fee_forms.dart';
import '../../core/i18n.dart';

/// Fee schedule labels in the selected language.
String frequencyLabel(FeeFrequency f) => switch (f) {
  FeeFrequency.once => tr('fee_once'),
  FeeFrequency.perTerm => tr('fee_per_term'),
  FeeFrequency.monthly => tr('fee_monthly'),
};

String groupKindLabel(FeeGroupKind g) => switch (g) {
  FeeGroupKind.classGroup => tr('fee_group_class'),
  FeeGroupKind.route => tr('fee_group_route'),
  FeeGroupKind.block => tr('fee_group_block'),
};

/// Paise as text for a form field: "500" or "500.50".
String _rupeesText(int paise) =>
    paise % 100 == 0 ? '${paise ~/ 100}' : (paise / 100).toStringAsFixed(2);

/// Fee types, schedules, assignments, deposits and totals by fee type for one plan.
class FeeSetupScreen extends StatefulWidget {
  const FeeSetupScreen({super.key, required this.id});

  final String id;

  @override
  State<FeeSetupScreen> createState() => _FeeSetupScreenState();
}

class _FeeSetupScreenState extends State<FeeSetupScreen> {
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

  /// Shows the plan a flow saved. A cancelled or refused change leaves the screen as it was.
  Future<void> _event(FeePlan plan, [String? id]) async {
    final old = plan.events[id] ?? {};
    final m = await showFeeForm(
      context,
      title: tr('biz_event'),
      fields: [
        FeeField('name', tr('staff_name'), initial: old['name'] ?? ''),
        FeeField(
          'kind',
          tr('biz_event'),
          choices: {
            for (final k in ['biz_holiday', 'biz_exam', 'biz_event']) k: tr(k),
          },
          initial: old['kind'] ?? 'biz_event',
        ),
        FeeField(
          'from',
          tr('biz_from'),
          date: true,
          initial: old['from'] ?? '',
        ),
        FeeField('to', tr('biz_to'), date: true, initial: old['to'] ?? ''),
        FeeField(
          'group',
          tr('fee_group_class'),
          optional: true,
          initial: old['group'] ?? '',
        ),
        if (id != null)
          FeeField(
            'action',
            tr('voice_edit'),
            choices: {'keep': tr('voice_edit'), 'remove': tr('ledger_remove')},
            initial: 'keep',
          ),
      ],
    );
    if (m == null || !mounted) {
      return;
    }
    final result = await runFeeChange(
      context,
      plan.id,
      (p) => p.event(
        id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        m['action'] == 'remove' ? null : m,
      ),
    );
    if (mounted) {
      _applied(result);
    }
  }

  Future<void> _term(FeePlan plan, [String? key]) async {
    final fields = await showFeeForm(
      context,
      title: tr('biz_term'),
      fields: [
        FeeField('name', tr('staff_name'), initial: plan.termDates[key] ?? ''),
        if (key == null) FeeField('day', tr('fee_due_date'), date: true),
        if (key != null)
          FeeField(
            'action',
            tr('voice_edit'),
            choices: {'keep': tr('voice_edit'), 'remove': tr('ledger_remove')},
          ),
      ],
    );
    if (fields == null || !mounted) return;
    final next = await runFeeChange(context, plan.id, (p) {
      if (key == null &&
          p.termDates.containsKey(fields['day']!.substring(0, 10))) {
        throw ArgumentError(tr('bridge_duplicate'));
      }
      return p.setTerm(
        DateTime.parse(key ?? fields['day']!),
        fields['action'] == 'remove' ? null : fields['name'],
      );
    });
    if (mounted) _applied(next);
  }

  void _applied(FeePlan? updated) {
    if (updated != null && mounted) setState(() => _plan = updated);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final plan = _plan;
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(
          plan == null
              ? tr('fee_title_setup')
              : trf('fee_setup_title', {'name': plan.name}),
        ),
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
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                SectionTitle(tr('fee_totals_title')),
                const SizedBox(height: 8),
                _TotalsCard(plan: plan),
                const SizedBox(height: 20),
                SectionTitle(tr('fee_academic_year')),
                OutlinedButton.icon(
                  onPressed: () => _event(plan),
                  icon: const Icon(Icons.event_available),
                  label: Text(tr('biz_event')),
                ),
                for (final e
                    in plan.events.entries.toList()..sort(
                      (a, b) => a.value['from']!.compareTo(b.value['from']!),
                    ))
                  ListTile(
                    title: Text(
                      "${e.value['name']} · ${tr(e.value['kind']!)} ${e.value['group'] ?? ''}",
                    ),
                    subtitle: Text("${e.value['from']} – ${e.value['to']}"),
                    onTap: () => _event(plan, e.key),
                    trailing: const Icon(Icons.edit_calendar),
                  ),

                OutlinedButton.icon(
                  onPressed: () => _term(plan),
                  icon: const Icon(Icons.add),
                  label: Text(tr('biz_term')),
                ),
                for (final key in plan.termDates.keys.toList()..sort())
                  ListTile(
                    title: Text(plan.termDates[key]!),
                    subtitle: Text(dayLabel(DateTime.parse(key))),
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: () => _term(plan, key),
                  ),
                if (plan.termDates.isNotEmpty) Text(tr('biz_dates')),
                if (plan.termDates.isEmpty) ...[
                  const SizedBox(height: 8),
                  MonovaCard(
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      title: Text(
                        trf('fee_starts_in', {
                          'month': FeeSetupFlows.monthName(
                            plan.academicYearStartMonth,
                          ),
                        }),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        tr('fee_academic_help'),
                        style: TextStyle(color: c.muted),
                      ),
                      trailing: TextButton(
                        onPressed: () async => _applied(
                          await FeeSetupFlows.setStartMonth(
                            context,
                            plan.id,
                            plan.academicYearStartMonth,
                          ),
                        ),
                        child: Text(tr('fee_change')),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                SectionTitle(tr('fee_types_title')),
                const SizedBox(height: 4),
                Text(tr('fee_types_help'), style: TextStyle(color: c.muted)),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.add_rounded),
                  label: Text(tr('fee_add_type')),
                  onPressed: () async => _applied(
                    await FeeSetupFlows.addFeeType(context, plan.id),
                  ),
                ),
                const SizedBox(height: 8),
                for (final t in plan.feeTypes)
                  _Row(
                    title: t.name,
                    subtitle:
                        '${frequencyLabel(t.frequency)} · '
                        '${t.defaultPaise > 0 ? trf('fee_suggested', {'amount': money(t.defaultPaise / 100)}) : tr('fee_no_suggested')}',
                  ),
                const SizedBox(height: 20),
                SectionTitle(tr('fee_schedules_title')),
                const SizedBox(height: 4),
                Text(
                  tr('fee_schedules_help'),
                  style: TextStyle(color: c.muted),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.add_rounded),
                  label: Text(tr('fee_add_schedule')),
                  onPressed: () async => _applied(
                    await FeeSetupFlows.addSchedule(context, plan.id),
                  ),
                ),
                const SizedBox(height: 8),
                for (final s in plan.schedules)
                  _Row(
                    title: s.name,
                    subtitle:
                        '${groupKindLabel(s.groupKind)} · '
                        '${s.lines.map((l) => '${plan.feeTypeById(l.feeTypeId)?.name ?? '?'} ${money(l.paise / 100)}').join(', ')}',
                  ),
                const SizedBox(height: 20),
                SectionTitle(tr('fee_assign_title')),
                const SizedBox(height: 4),
                Text(tr('fee_assign_help'), style: TextStyle(color: c.muted)),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.group_add_outlined),
                  label: Text(tr('fee_assign_action')),
                  onPressed: plan.schedules.isEmpty || plan.students.isEmpty
                      ? null
                      : () async =>
                            _applied(await FeeSetupFlows.assign(context, plan)),
                ),
                if (plan.schedules.isEmpty || plan.students.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      plan.schedules.isEmpty
                          ? tr('fee_add_schedule_first')
                          : tr('fee_add_student_first'),
                      style: TextStyle(color: c.muted),
                    ),
                  ),
                const SizedBox(height: 20),
                SectionTitle(tr('fee_deposits')),
                const SizedBox(height: 4),
                Text(tr('fee_deposits_help'), style: TextStyle(color: c.muted)),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.add_rounded),
                  label: Text(tr('fee_add_deposit')),
                  onPressed: plan.students.isEmpty
                      ? null
                      : () async => _applied(
                          await FeeSetupFlows.addDeposit(
                            context,
                            plan.id,
                            plan,
                          ),
                        ),
                ),
                const SizedBox(height: 8),
                if (plan.deposits.isEmpty)
                  MonovaCard(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      tr('fee_no_deposits'),
                      style: TextStyle(color: c.muted),
                    ),
                  ),
                for (final d in plan.deposits)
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
                const SizedBox(height: 12),
                Text(
                  tr('fee_joins_note'),
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ],
            ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: MonovaCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(subtitle, style: TextStyle(color: c.muted)),
          ],
        ),
      ),
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.plan});

  final FeePlan plan;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final totals = plan.totalsByFeeType(otherLabel: tr('trade_otherFees'));
    if (totals.isEmpty) {
      return MonovaCard(
        padding: const EdgeInsets.all(14),
        child: Text(tr('fee_no_fees'), style: TextStyle(color: c.muted)),
      );
    }
    return MonovaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          for (final t in totals)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    trf('fee_setup_totals', {
                      'due': money(t.duePaise / 100),
                      'paid': money(t.paidPaise / 100),
                      'left': money(t.outstandingPaise / 100),
                    }),
                    style: TextStyle(
                      color: t.outstandingPaise > 0 ? c.expense : c.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One deposit with what was kept, refunded and still held. Used on the setup page and each student's page.
class DepositTile extends StatelessWidget {
  const DepositTile({
    super.key,
    required this.plan,
    required this.deposit,
    required this.onDeduct,
    required this.onRefund,
  });

  final FeePlan plan;
  final FeeDeposit deposit;
  final VoidCallback onDeduct;
  final VoidCallback onRefund;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final held = plan.depositBalanceOf(deposit.id);
    final kept = plan.depositDeductions
        .where((d) => d.depositId == deposit.id)
        .fold<int>(0, (s, d) => s + d.paise);
    final back = plan.depositRefunds
        .where((r) => r.depositId == deposit.id)
        .fold<int>(0, (s, r) => s + r.paise);
    final student =
        plan.studentById(deposit.studentId)?.name ?? tr('fee_unknown_student');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: MonovaCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          title: Text(
            student,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            trf('fee_deposit_line', {
              'amount': money(deposit.paise / 100),
              'payer': deposit.payerName,
              'kept': money(kept / 100),
              'refunded': money(back / 100),
              'held': money(held / 100),
            }),
            style: TextStyle(color: c.muted),
          ),
          trailing: PopupMenuButton<String>(
            tooltip: tr('fee_deposit_actions'),
            onSelected: (v) => v == 'deduct' ? onDeduct() : onRefund(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'deduct',
                enabled: held > 0,
                child: Text(tr('fee_keep_part_menu')),
              ),
              PopupMenuItem(
                value: 'refund',
                enabled: held > 0,
                child: Text(tr('fee_refund')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Each flow asks for the details and applies the change. Each returns the updated plan, or null when cancelled or refused.
class FeeSetupFlows {
  FeeSetupFlows._();

  static Future<FeePlan?> addFeeType(
    BuildContext context,
    String planId,
  ) async {
    final m = await showFeeForm(
      context,
      title: tr('fee_add_type'),
      fields: [
        FeeField('name', tr('fee_type_name_hint')),
        FeeField(
          'frequency',
          tr('fee_frequency_hint'),
          choices: {
            'once': tr('fee_once'),
            'perTerm': tr('fee_per_term'),
            'monthly': tr('fee_monthly'),
          },
          initial: 'perTerm',
        ),
        FeeField(
          'default',
          tr('fee_suggested_hint'),
          number: true,
          optional: true,
        ),
      ],
    );
    if (m == null || !context.mounted) return null;
    final raw = m['default']!;
    final paise = raw.isEmpty ? 0 : rupeesToPaise(raw)!;
    return runFeeChange(
      context,
      planId,
      (p) => p.addFeeType(
        FeeType(
          id: FeeStore.newId('ftype'),
          name: m['name']!.trim(),
          defaultPaise: paise,
          frequency: FeeFrequency.values.byName(m['frequency']!),
        ),
      ),
    );
  }

  static Future<FeePlan?> addSchedule(
    BuildContext context,
    String planId,
  ) async {
    final plan = await _planOrNull(context, planId);
    if (plan == null || !context.mounted) return null;
    if (plan.feeTypes.isEmpty) {
      _say(context, tr('fee_add_type_first'));
      return null;
    }
    final m = await showFeeForm(
      context,
      title: tr('fee_add_schedule'),
      fields: [
        FeeField('name', tr('fee_schedule_name_hint')),
        FeeField(
          'kind',
          tr('fee_group'),
          choices: {
            'classGroup': tr('fee_group_class'),
            'route': tr('fee_group_route'),
            'block': tr('fee_group_block'),
          },
        ),
        for (final t in plan.feeTypes)
          FeeField(
            'line-${t.id}',
            trf('fee_amount_for', {'type': t.name}),
            number: true,
            optional: true,
            initial: t.defaultPaise > 0 ? _rupeesText(t.defaultPaise) : '',
          ),
      ],
    );
    if (m == null || !context.mounted) return null;
    final lines = <ScheduleLine>[
      for (final t in plan.feeTypes)
        if (m['line-${t.id}']!.isNotEmpty)
          ScheduleLine(
            feeTypeId: t.id,
            paise: rupeesToPaise(m['line-${t.id}']!)!,
          ),
    ];
    return runFeeChange(
      context,
      planId,
      (p) => p.addSchedule(
        FeeSchedule(
          id: FeeStore.newId('sched'),
          name: m['name']!.trim(),
          groupKind: FeeGroupKind.values.byName(m['kind']!),
          lines: lines,
        ),
      ),
    );
  }

  static Future<FeePlan?> assign(
    BuildContext context,
    FeePlan plan, {
    Set<String> selected = const {},
  }) async {
    final req = await FormSheet.show<_AssignRequest>(
      context,
      title: tr('fee_assign_title'),
      child: _AssignBody(plan: plan, selected: selected),
    );
    if (req == null || !context.mounted) return null;
    final now = DateTime.now();
    final updated = await runFeeChange(
      context,
      plan.id,
      (p) => p.assignSchedule(
        studentIds: req.studentIds,
        scheduleId: req.scheduleId,
        from: req.from,
        months: req.months,
        dueDay: req.dueDay,
        at: now,
      ),
    );
    if (updated != null && context.mounted) {
      final added = updated.items.length - plan.items.length;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            added > 0
                ? trf('trade_feesAdded', {'n': added})
                : tr('trade_noFeesAdded'),
          ),
        ),
      );
    }
    return updated;
  }

  static Future<FeePlan?> addDeposit(
    BuildContext context,
    String planId,
    FeePlan plan, {
    String? studentId,
  }) async {
    final m = await showFeeForm(
      context,
      title: tr('fee_add_deposit'),
      fields: [
        FeeField(
          'student',
          tr('fee_student'),
          choices: {for (final s in plan.students) s.id: s.displayName},
          initial: studentId ?? plan.students.first.id,
        ),
        FeeField('payer', tr('fee_paid_by'), initial: tr('fee_parent')),
        FeeField('amount', tr('fee_amount'), number: true),
        FeeField(
          'date',
          tr('fee_date'),
          date: true,
          initial: ymd(DateTime.now()),
        ),
      ],
    );
    if (m == null || !context.mounted) return null;
    final paise = rupeesToPaise(m['amount']!);
    if (paise == null) return null;
    final now = DateTime.now();
    return runFeeChange(
      context,
      planId,
      (p) => p.addDeposit(
        FeeDeposit(
          id: FeeStore.newId('dep'),
          studentId: m['student']!,
          payerName: m['payer']!.trim(),
          paise: paise,
          date: DateTime.parse(m['date']!),
          at: now,
        ),
      ),
    );
  }

  static Future<FeePlan?> deduct(
    BuildContext context,
    String planId,
    FeeDeposit deposit,
  ) async {
    final m = await showFeeForm(
      context,
      title: tr('fee_keep_part_title'),
      fields: [
        FeeField('amount', tr('fee_amount_keep'), number: true),
        FeeField('reason', tr('fee_reason_broken')),
      ],
    );
    if (m == null || !context.mounted) return null;
    final paise = rupeesToPaise(m['amount']!);
    if (paise == null) return null;
    final now = DateTime.now();
    return runFeeChange(
      context,
      planId,
      (p) => p.addDepositDeduction(
        FeeDepositDeduction(
          id: FeeStore.newId('ded'),
          depositId: deposit.id,
          paise: paise,
          reason: m['reason']!.trim(),
          at: now,
        ),
      ),
    );
  }

  static Future<FeePlan?> refund(
    BuildContext context,
    String planId,
    FeeDeposit deposit,
  ) async {
    final m = await showFeeForm(
      context,
      title: tr('fee_refund_deposit_title'),
      fields: [
        FeeField('amount', tr('fee_amount_refund'), number: true),
        FeeField('payee', tr('fee_paid_to'), initial: tr('fee_parent')),
      ],
    );
    if (m == null || !context.mounted) return null;
    final paise = rupeesToPaise(m['amount']!);
    if (paise == null) return null;
    final now = DateTime.now();
    return runFeeChange(
      context,
      planId,
      (p) => p.addDepositRefund(
        FeeDepositRefund(
          id: FeeStore.newId('drf'),
          depositId: deposit.id,
          paise: paise,
          payeeName: m['payee']!.trim(),
          at: now,
        ),
      ),
    );
  }

  static Future<FeePlan?> setStartMonth(
    BuildContext context,
    String planId,
    int current,
  ) async {
    final m = await showFeeForm(
      context,
      title: tr('fee_academic_year_title'),
      fields: [
        FeeField(
          'month',
          tr('fee_month'),
          choices: {for (var i = 1; i <= 12; i++) '$i': _monthName(i)},
          initial: '$current',
        ),
      ],
    );
    if (m == null || !context.mounted) return null;
    final month = int.parse(m['month']!);
    return runFeeChange(
      context,
      planId,
      (p) => p.setAcademicYearStartMonth(month),
    );
  }

  static String monthName(int month) => _monthName(month);

  static String _monthName(int month) => tr('fee_month_$month');

  static Future<FeePlan?> _planOrNull(
    BuildContext context,
    String planId,
  ) async {
    final plans = await inModule(context, FeeStore.loadPlans);
    for (final p in plans) {
      if (p.id == planId) return p;
    }
    return null;
  }

  static void _say(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(message)));
  }
}

class _AssignRequest {
  const _AssignRequest({
    required this.scheduleId,
    required this.studentIds,
    required this.from,
    required this.months,
    required this.dueDay,
  });

  final String scheduleId;
  final List<String> studentIds;
  final DateTime from;
  final int months;
  final int dueDay;
}

class _AssignBody extends StatefulWidget {
  const _AssignBody({required this.plan, required this.selected});
  final Set<String> selected;

  final FeePlan plan;

  @override
  State<_AssignBody> createState() => _AssignBodyState();
}

class _AssignBodyState extends State<_AssignBody> {
  late String _scheduleId = widget.plan.schedules.first.id;
  DateTime _from = DateTime.now();
  final _months = TextEditingController(text: '12');
  final _dueDay = TextEditingController(text: '10');
  late final _picked = <String>{...widget.selected};
  String? _error;

  @override
  void dispose() {
    _months.dispose();
    _dueDay.dispose();
    super.dispose();
  }

  Future<void> _pickFrom() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _from,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null && mounted) setState(() => _from = d);
  }

  void _save() {
    final months = int.tryParse(_months.text.trim());
    final dueDay = int.tryParse(_dueDay.text.trim());
    if (months == null || months < 1 || months > 24) {
      setState(() => _error = tr('fee_months_error'));
      return;
    }
    if (dueDay == null || dueDay < 1 || dueDay > 28) {
      setState(() => _error = tr('fee_due_error'));
      return;
    }
    if (_picked.isEmpty) {
      setState(() => _error = tr('fee_choose_student'));
      return;
    }
    Navigator.of(context).pop(
      _AssignRequest(
        scheduleId: _scheduleId,
        studentIds: _picked.toList(),
        from: _from,
        months: months,
        dueDay: dueDay,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _scheduleId,
          isExpanded: true,
          isDense: false,
          itemHeight: null,
          decoration: InputDecoration(labelText: tr('fee_schedule_label')),
          items: [
            for (final s in plan.schedules)
              DropdownMenuItem(value: s.id, child: Text(s.name)),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _scheduleId = v);
          },
        ),
        const SizedBox(height: 8),
        for (final line
            in plan.schedules.firstWhere((s) => s.id == _scheduleId).lines)
          if (plan.feeTypeById(line.feeTypeId) case final type?)
            Text(
              '${type.name} · ${money(line.paise / 100)} · ${frequencyLabel(type.frequency)}',
            ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.calendar_today_rounded, size: 18),
          label: Text(trf('fee_starting', {'date': dayLabel(_from)})),
          onPressed: _pickFrom,
        ),
        const SizedBox(height: 12),
        MonovaFieldPair(
          first: TextField(
            controller: _months,
            onChanged: (_) => setState(() {}),
            keyboardType: TextInputType.number,
            inputFormatters: wholeNumberFormatters,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              label: MonovaFieldLabel(tr('fee_months_hint')),
            ),
          ),
          second: TextField(
            controller: _dueDay,
            keyboardType: TextInputType.number,
            inputFormatters: wholeNumberFormatters,
            decoration: InputDecoration(
              label: MonovaFieldLabel(tr('fee_due_day_hint')),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          "${tr('fee_students')} · ${_picked.length}",
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final entry in {
              for (final s in plan.students)
                if (s.group.isNotEmpty || s.section.isNotEmpty)
                  (s.groupKey, s.sectionKey): [
                    s.group,
                    s.section,
                  ].where((v) => v.isNotEmpty).join(' · '),
            }.entries)
              FilterChip(
                label: Text(entry.value),
                selected: plan.students
                    .where((s) => s.belongsTo(entry.key.$1, entry.key.$2))
                    .every((s) => _picked.contains(s.id)),
                onSelected: (selected) => setState(() {
                  final ids = plan.students
                      .where((s) => s.belongsTo(entry.key.$1, entry.key.$2))
                      .map((s) => s.id);
                  if (selected) {
                    _picked.addAll(ids);
                  } else {
                    _picked.removeAll(ids);
                  }
                }),
              ),
          ],
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 280),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final s in plan.students)
                CheckboxListTile(
                  dense: true,
                  value: _picked.contains(s.id),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(s.displayName),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      _picked.add(s.id);
                    } else {
                      _picked.remove(s.id);
                    }
                  }),
                ),
            ],
          ),
        ),
        if (_picked.isNotEmpty)
          Builder(
            builder: (_) {
              final months = int.tryParse(_months.text) ?? 0;
              if (months < 1 || months > 24) return const SizedBox.shrink();
              final preview = plan.assignSchedule(
                studentIds: _picked.toList(),
                scheduleId: _scheduleId,
                from: _from,
                months: months,
                dueDay: 1,
                at: DateTime.now(),
              );
              final added = preview.items.skip(plan.items.length);
              return Text(
                "${tr('fin_bill_total_amount')} / ${money(added.fold<int>(0, (sum, item) => sum + item.amountPaise) / 100)}",
              );
            },
          ),
        FormErrorLine(_error),
        const SizedBox(height: 8),
        FilledButton(onPressed: _save, child: Text(tr('fee_assign_button'))),
      ],
    );
  }
}
