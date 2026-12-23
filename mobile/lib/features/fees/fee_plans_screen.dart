import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/fees/fee_plan.dart';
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
  Object? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final plans = await FeeStore.loadPlans();
      if (mounted) {
        setState(() {
          _plans = plans;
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
    if (name.isEmpty) return;
    final plan = FeePlan(id: FeeStore.newId('plan'), name: name);
    await FeeStore.savePlans([..._plans, plan]);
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
    final byPlan = {for (final p in _plans) p.id: p.summariesFor(today).values};
    final balances = {
      for (final entry in byPlan.entries)
        entry.key: FeeTotals(entry.value).remaining,
    };
    final totals = FeeTotals(byPlan.values.expand((s) => s));

    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('fee_title_plans'))),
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
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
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
                        style: Theme.of(context).textTheme.headlineSmall,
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
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          p.students.length == 1
                              ? currentLang == AppLang.en
                                    ? '1 student · outstanding ${money(balances[p.id]! / 100)}'
                                    : "1 ${tr('fee_student')} · ${trf('fee_outstanding', {'amount': money(balances[p.id]! / 100)})}"
                              : trf('fee_plan_summary', {
                                  'count': p.students.length,
                                  'amount': money(balances[p.id]! / 100),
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
    );
  }
}
