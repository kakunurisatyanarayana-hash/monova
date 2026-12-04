import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/bill_store.dart';
import '../../core/card_store.dart';
import '../../core/credit_ledger.dart';
import '../../core/data_revision.dart';
import '../../core/entry_store.dart';
import '../../core/format.dart';
import '../../core/loans.dart';
import '../../core/position.dart';
import '../../core/theme.dart';
import '../../core/ui/monova_components.dart';

/// The dashboard: quick actions, net position, money position, spending trend, liabilities and cards, split balances.
/// Every figure is worked out from the saved entries, credit, loans, cards and split bills. Lays out in two columns when wide.
class DashboardView extends StatefulWidget {
  const DashboardView({super.key});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  PositionSummary? _position;
  List<int> _dailySpend = const [];
  int _loansOutstanding = 0;
  int _loansOpen = 0;
  int _cards = 0;
  int _splitBills = 0;

  @override
  void initState() {
    super.initState();
    _load();
    dataRevision.addListener(_load);
  }

  @override
  void dispose() {
    dataRevision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final entries = await EntryStore.loadEntries();
    final accounts = await CreditLedgerStore.load();
    final loans = await LoanStore.load();
    final cards = await CardStore.load();
    final bills = await BillStore.load();

    // Spending for each day of this month, for the trend line.
    final days = DateTime(now.year, now.month + 1, 0).day;
    final daily = List<int>.filled(days, 0);
    for (final e in entries) {
      if (e.income || e.date.year != now.year || e.date.month != now.month) continue;
      daily[e.date.day - 1] += e.cents;
    }

    var outstanding = 0;
    var open = 0;
    for (final loan in loans) {
      final owed = loan.outstandingCents();
      if (owed > 0) {
        open++;
        outstanding += owed;
      }
    }

    if (mounted) {
      setState(() {
        _position = buildPosition(entries: entries, accounts: accounts, today: today);
        _dailySpend = daily;
        _loansOutstanding = outstanding;
        _loansOpen = open;
        _cards = cards.length;
        _splitBills = bills.length;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _position;
    if (p == null) return const SizedBox(height: 240);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final c = context.monova;

    final net = MonovaHeroFigure(
      label: 'Net position',
      value: money(p.netCents / 100),
      color: p.netCents >= 0 ? c.accentStart : c.expense,
    );
    final flow = Row(
      children: [
        Expanded(child: MonovaStatTile(label: 'Income', icon: Icons.south_west_rounded, value: money(p.monthIncomeCents / 100), color: c.income)),
        const SizedBox(width: 8),
        Expanded(child: MonovaStatTile(label: 'Spent', icon: Icons.north_east_rounded, value: money(p.monthSpentCents / 100), color: c.expense)),
        const SizedBox(width: 8),
        Expanded(child: MonovaStatTile(label: 'Left', icon: Icons.drag_handle_rounded, value: money(p.monthLeftCents / 100), color: p.monthLeftCents >= 0 ? c.income : c.expense)),
      ],
    );
    final money2 = _card(
      c,
      title: 'Money position',
      subtitle: 'Who owes you and whom you owe',
      child: Row(
        children: [
          Expanded(child: MonovaStatTile(label: 'To receive', icon: Icons.group_outlined, value: money(p.receivableCents / 100), color: c.income)),
          const SizedBox(width: 8),
          Expanded(child: MonovaStatTile(label: 'To pay', icon: Icons.person_outline_rounded, value: money(p.payableCents / 100), color: c.expense)),
        ],
      ),
    );
    final trend = _card(
      c,
      title: 'Spending this month',
      subtitle: 'Each day, as recorded',
      child: _dailySpend.every((v) => v == 0)
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text('No spending recorded this month yet.', style: TextStyle(color: c.muted)),
            )
          : SizedBox(height: 150, child: _trendChart(c)),
    );
    final liabilities = _card(
      c,
      title: 'Liabilities and cards',
      subtitle: 'Loans, repayments and saved cards. Not in your net position.',
      child: Row(
        children: [
          Expanded(child: MonovaStatTile(label: 'Loans to repay', icon: Icons.account_balance_outlined, value: money(_loansOutstanding / 100), color: c.expense)),
          const SizedBox(width: 8),
          Expanded(child: MonovaStatTile(label: 'Loans open', icon: Icons.receipt_long_outlined, value: '$_loansOpen')),
          const SizedBox(width: 8),
          Expanded(child: MonovaStatTile(label: 'Cards saved', icon: Icons.credit_card_outlined, value: '$_cards')),
        ],
      ),
    );
    final splits = _card(
      c,
      title: 'Split balances',
      subtitle: 'Shared expenses with friends, family or groups',
      action: TextButton.icon(
        onPressed: () => context.push('/tools/split'),
        icon: const Icon(Icons.add_circle_outline, size: 18),
        label: const Text('Split a bill'),
      ),
      child: Text(
        _splitBills == 0 ? 'No split bills yet. Create one to track shared expenses.' : '$_splitBills split bills saved.',
        style: TextStyle(color: c.muted),
      ),
    );

    final pairs = wide
        ? [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: money2), const SizedBox(width: 12), Expanded(child: trend)]),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: liabilities), const SizedBox(width: 12), Expanded(child: splits)]),
          ]
        : [money2, const SizedBox(height: 12), trend, const SizedBox(height: 12), liabilities, const SizedBox(height: 12), splits];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _quickStrip(c),
        const SizedBox(height: 14),
        net,
        const SizedBox(height: 10),
        flow,
        const SizedBox(height: 12),
        ...pairs,
      ],
    );
  }

  /// Quick actions in a fixed two-column grid. Every button has the same height and width, so the rows line up
  /// and nothing wraps to a different size on a phone.
  Widget _quickStrip(MonovaColors c) {
    Widget action(IconData icon, String label, String route, {bool primary = false}) {
      final content = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      );
      return SizedBox(
        height: 48,
        child: primary
            ? FilledButton(onPressed: () => context.push(route), child: content)
            : OutlinedButton(onPressed: () => context.push(route), child: content),
      );
    }

    return Column(
      children: [
        Row(children: [
          Expanded(child: action(Icons.north_east_rounded, 'Record spending', '/entries', primary: true)),
          const SizedBox(width: 8),
          Expanded(child: action(Icons.south_west_rounded, 'Record income', '/entries')),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: action(Icons.call_split_rounded, 'Split a bill', '/tools/split')),
          const SizedBox(width: 8),
          Expanded(child: action(Icons.lock_rounded, 'Open vault', '/vault-hub')),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: action(Icons.grid_view_rounded, 'All services', '/services')),
          const SizedBox(width: 8),
          Expanded(child: action(Icons.bar_chart_rounded, 'History', '/monthly-review')),
        ]),
      ],
    );
  }

  Widget _trendChart(MonovaColors c) {
    var running = 0;
    final spots = <FlSpot>[];
    for (var i = 0; i < _dailySpend.length; i++) {
      running += _dailySpend[i];
      spots.add(FlSpot((i + 1).toDouble(), running / 100));
    }
    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: false,
            color: c.expense,
            barWidth: 2,
            dotData: const FlDotData(show: false),
          ),
        ],
      ),
    );
  }

  Widget _card(MonovaColors c, {required String title, required String subtitle, required Widget child, Widget? action}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 15))),
              if (action != null) action,
            ],
          ),
          Text(subtitle, style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
