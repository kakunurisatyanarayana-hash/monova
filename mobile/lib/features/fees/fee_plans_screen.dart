import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/fees/fee_plan.dart';
import '../../core/fees/fee_store.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'fee_forms.dart';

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
      if (mounted) setState(() {
        _error = e;
        _loaded = true;
      });
    }
  }

  Future<void> _create() async {
    final m = await showFeeForm(
      context,
      title: 'New fee plan',
      fields: const [FeeField('name', 'Plan name (for example, Class 5, Term 2)')],
    );
    final name = m?['name']?.trim() ?? '';
    if (name.isEmpty) return;
    final plan = FeePlan(id: FeeStore.newId('plan'), name: name);
    await FeeStore.savePlans([..._plans, plan]);
    await _reload();
    if (mounted) context.push('/fees/${plan.id}');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final today = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: const MonovaPageTitle('Fee plans')),
      floatingActionButton: _loaded && _error == null
          ? FloatingActionButton.extended(
              onPressed: _create,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New plan'),
            )
          : null,
      body: !_loaded
          ? const LoadingBox()
          : _error != null
          ? ErrorState(error: _error!, onRetry: _reload)
          : _plans.isEmpty
          ? EmptyState(
              icon: Icons.school_outlined,
              title: 'No fee plans yet',
              message: 'Create a plan for a class, term or course. Then add students, their fees and payments.',
              actionLabel: 'New plan',
              onAction: _create,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                for (final p in _plans)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: MonovaCard(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                        title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '${p.students.length} students · '
                          'outstanding ${money(_outstanding(p, today) / 100)}',
                          style: TextStyle(color: c.muted),
                        ),
                        trailing: Icon(Icons.chevron_right_rounded, color: c.muted),
                        onTap: () => context.push('/fees/${p.id}'),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  int _outstanding(FeePlan p, DateTime today) =>
      p.students.fold<int>(0, (sum, s) => sum + p.summaryFor(s.id, today).outstandingPaise);
}
