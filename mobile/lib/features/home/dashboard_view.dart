import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../core/i18n.dart';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'business_tools_card.dart';
import 'work_summary.dart';
import '../../core/business/business_profile.dart';
import '../entries/entries_screens.dart';
import '../../core/bill_store.dart';
import '../../core/credit_ledger.dart';
import '../../core/data_revision.dart';
import '../../core/entry_store.dart';
import '../../core/format.dart';
import '../../core/position.dart';
import '../../core/theme.dart';
import '../../core/ui/monova_components.dart';

final dashboardAccountsProvider =
    Provider<Future<List<CreditAccount>> Function()>(
      (ref) => CreditLedgerStore.load,
    );

/// The dashboard: quick actions, net position, money position, spending trend and split balances.
/// Every figure is worked out from the saved entries, credit and split bills. Lays out in two columns when wide.
class DashboardView extends ConsumerStatefulWidget {
  const DashboardView({super.key, this.kind = BusinessKind.personal});
  final BusinessKind kind;

  @override
  ConsumerState<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends ConsumerState<DashboardView> {
  bool _failed = false;
  int _readId = 0;
  PositionSummary? _position;
  List<int> _dailySpend = const [];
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
    final request = ++_readId;
    try {
      await _read(request);
    } catch (_) {
      if (mounted && request == _readId) setState(() => _failed = true);
    }
  }

  Future<void> _read(int request) async {
    final loadAccounts = ref.read(dashboardAccountsProvider);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final entries = await EntryStore.loadEntries();
    final accounts = await loadAccounts();
    final bills = await BillStore.load();

    // Spending for each day of this month, for the trend line.
    final days = DateTime(now.year, now.month + 1, 0).day;
    final daily = List<int>.filled(days, 0);
    for (final e in entries) {
      if (e.income || e.date.year != now.year || e.date.month != now.month) {
        continue;
      }
      daily[e.date.day - 1] += e.cents;
    }

    if (mounted && request == _readId) {
      setState(() {
        _failed = false;
        _position = buildPosition(
          entries: entries,
          accounts: accounts,
          today: today,
        );
        _dailySpend = daily;
        _splitBills = bills.length;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _position;
    if (_failed) {
      return Column(
        children: [
          DashboardQuickActions(kind: widget.kind, primaryOnly: true),
          TextButton.icon(
            onPressed: () {
              setState(() {
                _failed = false;
                _position = null;
              });
              _load();
            },
            icon: const Icon(Icons.refresh),
            label: Text('${tr('trade_load')} ${tr('trade_retry')}'),
          ),
          DashboardQuickActions(kind: widget.kind, primaryOnly: false),
        ],
      );
    }
    if (p == null) {
      return Column(
        children: [
          DashboardQuickActions(kind: widget.kind, primaryOnly: true),
          SizedBox(height: 24),
          LinearProgressIndicator(),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, bounds) {
        final scale = MediaQuery.textScalerOf(context);
        final wide = bounds.maxWidth >= scale.scale(760);
        final c = context.monova;

        final net = MonovaHeroFigure(
          label: tr('home_net_position'),
          value: money(p.netCents / 100),
          color: p.netCents >= 0 ? c.accentStart : c.expense,
        );
        final flow = _stats(context, [
          Expanded(
            child: MonovaStatTile(
              label: tr('add_income'),
              icon: Icons.south_west_rounded,
              value: money(p.monthIncomeCents / 100),
              color: c.income,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: MonovaStatTile(
              label: tr('home_spent'),
              icon: Icons.north_east_rounded,
              value: money(p.monthSpentCents / 100),
              color: c.expense,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: MonovaStatTile(
              label: tr('home_left'),
              icon: Icons.drag_handle_rounded,
              value: money(p.monthLeftCents / 100),
              color: p.monthLeftCents >= 0 ? c.income : c.expense,
            ),
          ),
        ]);
        final money2 = _card(
          c,
          title: tr('home_money_position'),
          subtitle: tr('home_who_owes'),
          child: _stats(context, [
            Expanded(
              child: MonovaStatTile(
                label: tr('home_to_receive'),
                icon: Icons.group_outlined,
                value: money(p.receivableCents / 100),
                color: c.income,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MonovaStatTile(
                label: tr('home_to_pay'),
                icon: Icons.person_outline_rounded,
                value: money(p.payableCents / 100),
                color: c.expense,
              ),
            ),
          ]),
        );
        final trend = _card(
          c,
          title: tr('home_spending_this_month'),
          subtitle: tr('home_each_day'),
          child: _dailySpend.every((v) => v == 0)
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    tr('home_no_spend_yet'),
                    style: TextStyle(color: c.muted),
                  ),
                )
              : SizedBox(height: 150, child: _trendChart(c)),
        );
        final splits = _card(
          c,
          title: tr('home_split_balances'),
          subtitle: tr('home_split_sub'),
          child: Text(
            _splitBills == 0
                ? tr('home_no_split_bills')
                : trf('home_n_split_bills_saved', {'n': _splitBills}),
            style: TextStyle(color: c.muted),
          ),
        );

        final pairs = <Widget>[
          if (wide && _dailySpend.any((v) => v > 0))
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: money2),
                const SizedBox(width: 12),
                Expanded(child: trend),
              ],
            )
          else ...[
            money2,
            if (_dailySpend.any((v) => v > 0)) ...[
              const SizedBox(height: 12),
              trend,
            ],
          ],
          if (_splitBills > 0) ...[const SizedBox(height: 12), splits],
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DashboardQuickActions(kind: widget.kind, primaryOnly: true),
            const SizedBox(height: 14),
            if (widget.kind == BusinessKind.personal)
              net
            else
              WorkSummary(widget.kind, key: ValueKey(widget.kind)),
            const SizedBox(height: 10),
            DashboardQuickActions(kind: widget.kind, primaryOnly: false),
            const SizedBox(height: 14),
            Text(
              tr('money_this_month'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            flow,
            const SizedBox(height: 12),
            if (widget.kind != BusinessKind.personal) ...[
              net,
              const SizedBox(height: 12),
            ],
            ...pairs,
          ],
        );
      },
    );
  }

  Widget _stats(BuildContext context, List<Widget> children) => LayoutBuilder(
    builder: (context, bounds) {
      final count = (children.length + 1) ~/ 2;
      if (bounds.maxWidth >=
          MediaQuery.textScalerOf(context).scale(126) * count) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final child in children)
            if (child is Expanded) child.child else const SizedBox(height: 8),
        ],
      );
    },
  );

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
          // Do not force adjacent end labels such as 30 and 31.
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 7,
              maxIncluded: false,
              reservedSize: 32,
            ),
          ),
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

  Widget _card(
    MonovaColors c, {
    required String title,
    required String subtitle,
    required Widget child,
    Widget? action,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.cardFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: c.ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              ?action,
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

class DashboardQuickActions extends StatelessWidget {
  const DashboardQuickActions({
    super.key,
    this.kind = BusinessKind.personal,
    this.primaryOnly,
  });
  final BusinessKind kind;
  final bool? primaryOnly;

  @override
  Widget build(BuildContext context) {
    Widget action(
      IconData icon,
      String label,
      String route, {
      bool primary = false,
      VoidCallback? onPressed,
    }) {
      final content = LayoutBuilder(
        builder: (context, bounds) {
          final text = Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: bounds.maxWidth < 136 ? 13 : 14),
          );
          if (bounds.maxWidth < MediaQuery.textScalerOf(context).scale(136)) {
            return text;
          }
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 8),
              Flexible(child: text),
            ],
          );
        },
      );
      const style = ButtonStyle(
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 5, vertical: 8),
        ),
      );
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: primary
            ? FilledButton(
                style: style,
                onPressed: onPressed ?? () => context.push(route),
                child: content,
              )
            : OutlinedButton(
                style: style,
                onPressed: onPressed ?? () => context.push(route),
                child: content,
              ),
      );
    }

    final primary = kind == BusinessKind.personal
        ? [
            action(
              Icons.north_east_rounded,
              tr('shell_record_spending'),
              '/entries',
              primary: true,
              onPressed: () => showLocalMoneyEntry(context, income: false),
            ),
            action(
              Icons.south_west_rounded,
              tr('shell_record_income'),
              '/entries',
              onPressed: () => showLocalMoneyEntry(context, income: true),
            ),
          ]
        : [
            for (final (index, m) in visibleModulesFor(kind).take(2).indexed)
              action(
                businessModuleIcon(m),
                businessModuleLabel(m),
                m.routePrefix!,
                primary: index == 0,
              ),
          ];
    final actions = [
      if (primaryOnly != false) ...primary,
      if (primaryOnly != true) ...[
        if (kind == BusinessKind.personal) ...[
          action(Icons.people_outline_rounded, tr('ux_people'), '/ledger'),
          action(
            Icons.notifications_active_outlined,
            tr('reminders_title'),
            '/reminders',
          ),
        ] else ...[
          if (visibleModulesFor(kind).take(2).contains(AppModule.ledger))
            action(
              Icons.notifications_active_outlined,
              tr('reminders_title'),
              '/reminders',
            )
          else
            action(Icons.people_outline_rounded, tr('ux_people'), '/ledger'),
          action(
            Icons.groups_outlined,
            tr('desk_team'),
            '/register?desk=${switch (kind) {
              BusinessKind.organisation => 'fees',
              BusinessKind.hotel || BusinessKind.propertyOwner => 'rooms',
              BusinessKind.restaurant => 'tables',
              _ => 'stock',
            }}',
          ),
        ],
        action(Icons.bar_chart_rounded, tr('shell_history'), '/monthly-review'),
        action(Icons.grid_view_rounded, tr('nav_all_services'), '/services'),
      ],
    ];
    return LayoutBuilder(
      builder: (context, bounds) {
        final scale = MediaQuery.textScalerOf(context);
        final columns = bounds.maxWidth >= scale.scale(720)
            ? actions.length
            : bounds.maxWidth >= scale.scale(280)
            ? 2
            : 1;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final action in actions)
              SizedBox(
                width: (bounds.maxWidth - (columns - 1) * 8) / columns,
                child: action,
              ),
          ],
        );
      },
    );
  }
}
