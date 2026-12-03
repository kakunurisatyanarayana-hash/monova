import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/entry_store.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/ui/monova_components.dart';

/// Monthly review: pick a month, see what came in and what went out, where the spending went, and the history.
/// Shows Spent, Income and History as tabs. A six-month bar chart shows how each month compares.
class MonthlyReviewScreen extends StatefulWidget {
  const MonthlyReviewScreen({super.key});

  @override
  State<MonthlyReviewScreen> createState() => _MonthlyReviewScreenState();
}

class _MonthlyReviewScreenState extends State<MonthlyReviewScreen> {
  List<MoneyEntry>? _entries;
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  /// 'spent', 'income' or 'history'.
  String _tab = 'spent';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final entries = await EntryStore.loadEntries();
    if (mounted) setState(() => _entries = entries);
  }

  void _moveMonth(int by) => setState(() => _month = DateTime(_month.year, _month.month + by));

  String _monthName(DateTime d) {
    const names = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    return '${names[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final entries = _entries;
    return Scaffold(
      appBar: AppBar(title: const Text('Monthly review')),
      body: entries == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _monthPicker(c),
                const SizedBox(height: 12),
                _summary(c, entries),
                const SizedBox(height: 12),
                MonovaSegmentedTabs<String>(
                  segments: const [('spent', 'Spent'), ('income', 'Income'), ('history', 'History')],
                  selected: _tab,
                  onChanged: (v) => setState(() => _tab = v),
                ),
                const SizedBox(height: 12),
                if (_tab != 'history') _categoryPie(c, entries),
                if (_tab != 'history') const SizedBox(height: 12),
                _lines(c, entries),
                const SizedBox(height: 16),
                _sixMonths(c, entries),
              ],
            ),
    );
  }

  Widget _monthPicker(MonovaColors c) {
    return Row(
      children: [
        IconButton(tooltip: 'Previous month', icon: const Icon(Icons.chevron_left_rounded), onPressed: () => _moveMonth(-1)),
        Expanded(
          child: Text(
            _monthName(_month),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.ink),
          ),
        ),
        IconButton(tooltip: 'Next month', icon: const Icon(Icons.chevron_right_rounded), onPressed: () => _moveMonth(1)),
      ],
    );
  }

  Widget _summary(MonovaColors c, List<MoneyEntry> entries) {
    final s = monthSummary(entries, _month.year, _month.month);
    return Row(
      children: [
        Expanded(child: MonovaStatTile(label: 'Income', value: money(s.income / 100), color: c.income)),
        const SizedBox(width: 8),
        Expanded(child: MonovaStatTile(label: 'Spent', value: money(s.spent / 100), color: c.expense)),
        const SizedBox(width: 8),
        Expanded(
          child: MonovaStatTile(
            label: 'Left over',
            value: money(s.savings / 100),
            color: s.savings >= 0 ? c.income : c.expense,
          ),
        ),
      ],
    );
  }

  Widget _categoryPie(MonovaColors c, List<MoneyEntry> entries) {
    final isSpent = _tab == 'spent';
    final list = isSpent
        ? spendingByCategory(entries, _month.year, _month.month)
        : _incomeByCategory(entries, _month);
    if (list.isEmpty) {
      return Text(isSpent ? 'Nothing spent this month.' : 'No income this month.', style: TextStyle(color: c.muted));
    }
    final total = list.fold<int>(0, (sum, e) => sum + e.value);
    final colors = [c.accentStart, c.expense, c.income, const Color(0xFFB39DDB), const Color(0xFFFFB74D), const Color(0xFF90A4AE)];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            height: 120,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 30,
                sections: [
                  for (var i = 0; i < list.length; i++)
                    PieChartSectionData(
                      value: list[i].value.toDouble(),
                      color: colors[i % colors.length],
                      radius: 24,
                      showTitle: false,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < list.length && i < 6; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Container(width: 10, height: 10, decoration: BoxDecoration(color: colors[i % colors.length], shape: BoxShape.circle)),
                        const SizedBox(width: 8),
                        Expanded(child: Text(list[i].key, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.ink, fontSize: 13))),
                        Text(
                          '${money(list[i].value / 100)} · ${(list[i].value * 100 / total).round()}%',
                          style: TextStyle(color: c.ink, fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<MapEntry<String, int>> _incomeByCategory(List<MoneyEntry> entries, DateTime month) {
    final totals = <String, int>{};
    for (final e in entries) {
      if (!e.income || e.date.year != month.year || e.date.month != month.month) continue;
      totals[e.category] = (totals[e.category] ?? 0) + e.cents;
    }
    return totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  Widget _lines(MonovaColors c, List<MoneyEntry> entries) {
    final inMonth = entries
        .where((e) => e.date.year == _month.year && e.date.month == _month.month)
        .where((e) => _tab == 'history' || (_tab == 'income' ? e.income : !e.income))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    if (inMonth.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text('Nothing recorded here for ${_monthName(_month)}.', style: TextStyle(color: c.muted)),
      );
    }
    return MonovaRecordGroup(
      children: [
        for (final e in inMonth)
          MonovaRecordRow(
            letter: e.title.isEmpty ? '?' : e.title[0],
            title: e.title,
            subtitle: '${e.category} · ${e.date.day.toString().padLeft(2, '0')}/${e.date.month.toString().padLeft(2, '0')}',
            amount: '${e.income ? '+' : '-'} ${money(e.cents / 100)}',
            amountColor: e.income ? c.income : c.expense,
            onTap: () => context.push('/entries'),
          ),
      ],
    );
  }

  Widget _sixMonths(MonovaColors c, List<MoneyEntry> entries) {
    final months = [for (var i = 5; i >= 0; i--) DateTime(_month.year, _month.month - i)];
    final summaries = [for (final m in months) monthSummary(entries, m.year, m.month)];
    var top = 0;
    for (final s in summaries) {
      if (s.income > top) top = s.income;
      if (s.spent > top) top = s.spent;
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Last six months', style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Row(
            children: [
              Container(width: 10, height: 10, color: c.income),
              const SizedBox(width: 4),
              Text('Income', style: TextStyle(color: c.muted, fontSize: 12)),
              const SizedBox(width: 12),
              Container(width: 10, height: 10, color: c.expense),
              const SizedBox(width: 4),
              Text('Spent', style: TextStyle(color: c.muted, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 160,
            child: BarChart(
              BarChartData(
                maxY: top == 0 ? 1 : top / 100 * 1.15,
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      getTitlesWidget: (value, meta) {
                        final i = value.toInt();
                        if (i < 0 || i >= months.length) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${months[i].month}/${months[i].year % 100}',
                            style: TextStyle(color: c.muted, fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < summaries.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 3,
                      barRods: [
                        BarChartRodData(toY: summaries[i].income / 100, color: c.income, width: 9, borderRadius: BorderRadius.circular(3)),
                        BarChartRodData(toY: summaries[i].spent / 100, color: c.expense, width: 9, borderRadius: BorderRadius.circular(3)),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
