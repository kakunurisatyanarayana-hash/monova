import 'package:flutter/material.dart';

import '../../core/credit_ledger.dart';
import '../../core/data_revision.dart';
import '../../core/entry_store.dart';
import '../../core/format.dart';
import '../../core/position.dart';
import '../../core/theme.dart';
import '../../core/ui/monova_components.dart';

/// "Your position" on Home: one figure for the net position, this month's flow, and what is owed each way.
/// Built only from what has been recorded in the app. Loans and card dues are shown separately.
class PositionCard extends StatefulWidget {
  const PositionCard({super.key});

  @override
  State<PositionCard> createState() => _PositionCardState();
}

class _PositionCardState extends State<PositionCard> {
  PositionSummary? _position;

  @override
  void initState() {
    super.initState();
    _load();
    // Reload when any saved entry, credit or loan changes, so the figures are never stale.
    dataRevision.addListener(_load);
  }

  @override
  void dispose() {
    dataRevision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final entries = await EntryStore.loadEntries();
    final accounts = await CreditLedgerStore.load();
    final now = DateTime.now();
    final position = buildPosition(
      entries: entries,
      accounts: accounts,
      today: DateTime(now.year, now.month, now.day),
    );
    if (mounted) setState(() => _position = position);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final p = _position;
    if (p == null) return const SizedBox(height: 120);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonovaHeroFigure(
          label: 'Your position, from what you recorded here',
          value: money(p.netCents / 100),
          color: p.netCents >= 0 ? c.accentStart : c.expense,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: MonovaStatTile(label: 'In this month', value: money(p.monthIncomeCents / 100), color: c.income)),
            const SizedBox(width: 8),
            Expanded(child: MonovaStatTile(label: 'Spent this month', value: money(p.monthSpentCents / 100), color: c.expense)),
            const SizedBox(width: 8),
            Expanded(
              child: MonovaStatTile(
                label: 'Left this month',
                value: money(p.monthLeftCents / 100),
                color: p.monthLeftCents >= 0 ? c.income : c.expense,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: MonovaStatTile(label: 'Customers owe you', value: money(p.receivableCents / 100))),
            const SizedBox(width: 8),
            Expanded(child: MonovaStatTile(label: 'You owe others', value: money(p.payableCents / 100), color: c.expense)),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Loans and card dues are shown in their own section, not here. Bank accounts will be added later.',
          style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }
}
