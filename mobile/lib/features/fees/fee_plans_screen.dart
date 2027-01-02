import '../desk/live_host.dart';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/fees/fee_plan.dart';
import '../../core/business/work_suggestions.dart';
import '../../core/fees/fee_store.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'fee_forms.dart';
import 'fee_totals.dart';
import '../../core/i18n.dart';

/// Fee plans kept on this device: a class, a term or a course, each with its students and fees.
class FeePlansScreen extends StatefulWidget {
  const FeePlansScreen({super.key});

  @override
  State<FeePlansScreen> createState() => _FeePlansScreenState();
}

class _FeePlansScreenState extends State<FeePlansScreen> {
  List<FeePlan> _plans = const [];
  bool _loaded = false;
  final _search = TextEditingController();
  bool _overdue = false;
  Cohort? _group;
  Map<Cohort, ({String label, FeeTotals totals})> _groups = {};

  DateTime? _summaryDay;
  Map<String, Map<String, FeeStudentSummary>> _summaries = const {};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Object? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final plans = await inModule(context, FeeStore.loadPlans);
      if (mounted) {
        setState(() {
          _plans = plans;
          _summaryDay = null;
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

  Future<void> _create() async {
    final m = await showFeeForm(
      context,
      title: tr('fee_new_plan_title'),
      fields: [FeeField('name', tr('fee_plan_name_hint'))],
    );
    final name = m?['name']?.trim() ?? '';
    if (!mounted || name.isEmpty) return;
    final plan = FeePlan(id: FeeStore.newId('plan'), name: name);
    try {
      await inModule(
        context,
        () => FeeStore.savePlans([..._plans, plan]),
        write: true,
      );
    } catch (_) {
      if (mounted) await _reload();
      return;
    }
    if (!mounted) return;
    await _reload();
    if (mounted) await _open(plan.id);
  }

  Future<void> _open(String id) async {
    await context.push('/fees/$id');
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final today = DateTime.now();
    final received = _plans
        .expand((p) => p.payments)
        .where((p) => DateUtils.isSameDay(today, p.date))
        .fold<int>(0, (v, p) => v + p.paise);
    final returned = _plans
        .expand((p) => p.refunds)
        .where((r) => DateUtils.isSameDay(today, r.at.toLocal()))
        .fold<int>(0, (v, r) => v + r.paise);
    // Do not reallocate the entire school's payments on each search keystroke.
    if (!DateUtils.isSameDay(today, _summaryDay)) {
      _summaries = {for (final p in _plans) p.id: p.summariesFor(today)};
      _groups = feeGroups(_plans, _summaries);
      if (!_groups.containsKey(_group)) _group = null;
      _summaryDay = today;
    }
    final summaries = _summaries;
    final byPlan = {for (final p in _plans) p.id: summaries[p.id]!.values};
    final query = _search.text.trim().toLowerCase();
    final filtering = query.isNotEmpty || _overdue || _group != null;
    final matches = [
      if (filtering)
        for (final p in _plans)
          for (final s in p.students)
            if ((_group == null || _group == cohortOf(p, s)) &&
                (!_overdue || summaries[p.id]![s.id]!.overduePaise > 0) &&
                '${s.displayName} ${s.contact} ${p.name}'
                    .toLowerCase()
                    .contains(query))
              (plan: p, student: s, summary: summaries[p.id]![s.id]!),
    ];
    if (_overdue || _group != null) {
      matches.sort((a, b) {
        final byLate = b.summary.overduePaise.compareTo(a.summary.overduePaise);
        if (byLate != 0) return byLate;
        final byAmount = b.summary.outstandingPaise.compareTo(
          a.summary.outstandingPaise,
        );
        return byAmount != 0
            ? byAmount
            : a.student.displayName.compareTo(b.student.displayName);
      });
    }
    final balances = {
      for (final entry in byPlan.entries)
        entry.key: FeeTotals(entry.value).remaining,
    };
    final totals = FeeTotals(byPlan.values.expand((s) => s));

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (!isLive(context))
            IconButton(
              tooltip: tr('staff_title'),
              icon: const Icon(Icons.badge_outlined),
              onPressed: () => context.push('/staff'),
            ),
          IconButton(
            tooltip: tr('desk_title'),
            icon: const Icon(Icons.point_of_sale_outlined),
            onPressed: () => context.push('/register?desk=fees'),
          ),
        ],
        title: MonovaPageTitle(tr('fee_title_plans')),
      ),
      bottomNavigationBar: _loaded && _plans.isNotEmpty && _error == null
          ? PageActionBar(
              onPressed: _create,
              icon: const Icon(Icons.add_rounded),
              label: Text(tr('fee_new_plan')),
            )
          : null,
      body: !_loaded
          ? const LoadingBox()
          : _error != null
          ? ErrorState(error: _error!, onRetry: _reload)
          : _plans.isEmpty
          ? EmptyState(
              icon: Icons.school_outlined,
              title: tr('fee_no_plans_title'),
              message: tr('fee_no_plans_msg'),
              actionLabel: tr('fee_new_plan'),
              onAction: _create,
            )
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _search,
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search),
                            label: MonovaFieldLabel(tr('trade_find')),
                            suffixIcon: _search.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: MaterialLocalizations.of(context)
                                        .clearButtonTooltip,
                                    icon: const Icon(Icons.clear),
                                    onPressed: () => setState(_search.clear),
                                  ),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        if (_groups.isNotEmpty)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.groups_outlined),
                            title: Text(
                              _groups[_group]?.label ?? tr('fee_group'),
                            ),
                            trailing: _group == null
                                ? const Icon(Icons.expand_more)
                                : IconButton(
                                    tooltip: tr('common_cancel'),
                                    icon: const Icon(Icons.close),
                                    onPressed: () =>
                                        setState(() => _group = null),
                                  ),
                            onTap: () async {
                              final ranked = _groups.entries.toList()
                                ..sort((a, b) {
                                  final late = b.value.totals.overdue.compareTo(
                                    a.value.totals.overdue,
                                  );
                                  return late != 0
                                      ? late
                                      : a.value.label.compareTo(b.value.label);
                                });
                              final picked = await FormSheet.show<Cohort>(
                                context,
                                title: tr('fee_group'),
                                child: Builder(
                                  builder: (sheet) => Column(
                                    children: [
                                      for (final row in ranked)
                                        ListTile(
                                          title: Text(row.value.label),
                                          subtitle: Text(
                                            [
                                              "${tr('fee_paid')} · ${money(row.value.totals.paid / 100)}",
                                              trf('fee_outstanding', {
                                                'amount': money(
                                                  row.value.totals.remaining /
                                                      100,
                                                ),
                                              }),
                                              if (row.value.totals.overdue > 0)
                                                trf('fee_overdue_part', {
                                                  'amount': money(
                                                    row.value.totals.overdue /
                                                        100,
                                                  ),
                                                }),
                                            ].join(' · '),
                                          ),
                                          onTap: () =>
                                              Navigator.pop(sheet, row.key),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                              if (mounted &&
                                  picked != null &&
                                  _groups.containsKey(picked)) {
                                setState(() {
                                  _group = picked;
                                  _search.clear();
                                  _overdue = false;
                                });
                              }
                            },
                          ),
                        FilterChip(
                          label: Text(tr('fee_overdue')),
                          selected: _overdue,
                          onSelected: (v) => setState(() => _overdue = v),
                        ),
                        if (filtering && matches.isEmpty)
                          Text(tr('trade_none')),
                        if (matches.isNotEmpty)
                          MonovaCard(
                            child: FeeTotalsView(
                              FeeTotals(matches.map((m) => m.summary)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (filtering)
                  SliverList.builder(
                    itemCount: matches.length,
                    itemBuilder: (context, i) {
                      final m = matches[i];
                      return ListTile(
                        title: Text(m.student.displayName),
                        subtitle: Text(
                          '${m.plan.name}\n${trf('fee_outstanding', {'amount': money(m.summary.outstandingPaise / 100)})}',
                        ),
                        trailing: IconButton(
                          tooltip: tr('fee_record_payment'),
                          icon: const Icon(Icons.payments_outlined),
                          onPressed: () async {
                            await FeeFlows.recordPayment(
                              context,
                              m.plan.id,
                              m.student,
                            );
                            if (mounted) await _reload();
                          },
                        ),
                        onTap: () async {
                          await context.push(
                            '/fees/${m.plan.id}/student/${m.student.id}',
                          );
                          if (mounted) await _reload();
                        },
                      );
                    },
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    sliver: SliverList.list(
                      children: [
                        MonovaCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FeeTotalsView(totals),
                              const Divider(),
                              Text(
                                '${tr('mcal_today')} · ${tr('trade_net')}',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                money((received - returned) / 100),
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              Text(
                                '${tr('fee_payments')} ${money(received / 100)} · ${tr('actv_refunds')} ${money(returned / 100)}',
                              ),
                              Text(tr('trade_exclude')),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        for (final p in _plans)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: MonovaCard(
                              padding: EdgeInsets.zero,
                              child: ListTile(
                                title: Text(
                                  p.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  p.students.length == 1
                                      ? currentLang == AppLang.en
                                            ? '1 student · outstanding ${money(balances[p.id]! / 100)}'
                                            : "1 ${tr('fee_student')} · ${trf('fee_outstanding', {'amount': money(balances[p.id]! / 100)})}"
                                      : trf('fee_plan_summary', {
                                          'count': p.students.length,
                                          'amount': money(
                                            balances[p.id]! / 100,
                                          ),
                                        }),
                                  style: TextStyle(color: c.muted),
                                ),
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  color: c.muted,
                                ),
                                onTap: () => _open(p.id),
                              ),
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
