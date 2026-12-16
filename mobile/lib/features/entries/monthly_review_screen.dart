import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/data_revision.dart';
import '../../core/entry_store.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/ui/monova_components.dart';

/// Review of income and spending for a month, a quarter or a year, with the categories and a six-month comparison.
class MonthlyReviewScreen extends StatefulWidget {
  const MonthlyReviewScreen({super.key});

  @override
  State<MonthlyReviewScreen> createState() => _MonthlyReviewScreenState();
}

class _MonthlyReviewScreenState extends State<MonthlyReviewScreen> {
  List<MoneyEntry>? _entries;

  /// The first day of the month the period is anchored to.
  DateTime _anchor = DateTime(DateTime.now().year, DateTime.now().month);

  /// 'month', 'quarter' or 'year'.
  String _period = 'month';

  /// 'spent', 'income' or 'history'.
  String _tab = 'spent';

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
    final entries = await EntryStore.loadEntries();
    if (mounted) setState(() => _entries = entries);
  }

  // The first and last month covered by the current period.
  int get _startMonth => _period == 'quarter' ? ((_anchor.month - 1) ~/ 3) * 3 + 1 : (_period == 'year' ? 1 : _anchor.month);
  int get _endMonth => _period == 'quarter' ? _startMonth + 2 : (_period == 'year' ? 12 : _anchor.month);

  bool _inPeriod(DateTime d) => d.year == _anchor.year && d.month >= _startMonth && d.month <= _endMonth;

  void _move(int dir) {
    final step = _period == 'quarter' ? 3 : (_period == 'year' ? 12 : 1);
    setState(() => _anchor = DateTime(_anchor.year, _anchor.month + dir * step));
  }

  String get _periodWord => _period == 'quarter' ? tr('ledger_review_word_quarter') : (_period == 'year' ? tr('ledger_review_word_year') : tr('ledger_review_word_month'));

  String get _periodLabel {
    if (_period == 'year') return '${_anchor.year}';
    if (_period == 'quarter') return trf('ledger_review_quarter_label', {'q': (_startMonth - 1) ~/ 3 + 1, 'year': _anchor.year});
    return '${tr('mcal_m_${_anchor.month}')} ${_anchor.year}';
  }

  /// Income and spending in the period, from the saved entries.
  ({int income, int spent}) _totals(List<MoneyEntry> entries) {
    var income = 0;
    var spent = 0;
    for (final e in entries) {
      if (!_inPeriod(e.date)) continue;
      if (e.isLoanReceipt) continue;
      if (e.isIncomeEntry) {
        income += e.cents;
      } else {
        spent += e.cents;
      }
    }
    return (income: income, spent: spent);
  }

  /// The categories in the period for spending or for income, largest first.
  List<MapEntry<String, int>> _categories(List<MoneyEntry> entries, bool income) {
    final totals = <String, int>{};
    for (final e in entries) {
      if (e.income != income || !_inPeriod(e.date)) continue;
      totals[e.category] = (totals[e.category] ?? 0) + e.cents;
    }
    return totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final entries = _entries;
    return Scaffold(
      appBar: AppBar(title: Text(tr('ledger_review_title'))),
      body: entries == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                MonovaSegmentedTabs<String>(
                  segments: [('month', tr('mcal_label_month')), ('quarter', tr('ledger_review_word_quarter_cap')), ('year', tr('ledger_review_word_year_cap'))],
                  selected: _period,
                  onChanged: (v) => setState(() => _period = v),
                ),
                const SizedBox(height: 10),
                _periodPicker(c, entries),
                const SizedBox(height: 12),
                _summary(c, entries),
                const SizedBox(height: 12),
                MonovaSegmentedTabs<String>(
                  segments: [('spent', tr('ledger_review_spent')), ('income', tr('ledger_review_income')), ('history', tr('ledger_review_history'))],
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

  /// Every period from the earliest entry up to now, newest first, so any month, quarter or year can be picked.
  List<DateTime> _periodStarts(List<MoneyEntry> entries) {
    final now = DateTime.now();
    var earliest = DateTime(now.year, now.month);
    for (final e in entries) {
      final d = DateTime(e.date.year, e.date.month);
      if (d.isBefore(earliest)) earliest = d;
    }
    final step = _period == 'quarter' ? 3 : (_period == 'year' ? 12 : 1);
    // Start each period on its first month: a quarter starts in Jan, Apr, Jul or Oct; a year in January.
    DateTime start(DateTime d) {
      if (_period == 'year') return DateTime(d.year, 1);
      if (_period == 'quarter') return DateTime(d.year, ((d.month - 1) ~/ 3) * 3 + 1);
      return DateTime(d.year, d.month);
    }

    final first = start(earliest);
    final last = start(now);
    final out = <DateTime>[];
    for (var d = last; !d.isBefore(first); d = DateTime(d.year, d.month - step)) {
      out.add(d);
    }
    return out;
  }

  String _periodName(DateTime d) {
    if (_period == 'year') return '${d.year}';
    if (_period == 'quarter') return trf('ledger_review_quarter_label', {'q': (d.month - 1) ~/ 3 + 1, 'year': d.year});
    return '${tr('mcal_m_${d.month}')} ${d.year}';
  }

  Widget _periodPicker(MonovaColors c, List<MoneyEntry> entries) {
    final starts = _periodStarts(entries);
    final current = _periodStarts(entries).firstWhere(
      (d) => d.year == _anchor.year && d.month == (_period == 'year' ? 1 : (_period == 'quarter' ? ((_anchor.month - 1) ~/ 3) * 3 + 1 : _anchor.month)),
      orElse: () => starts.first,
    );
    return DropdownButtonFormField<DateTime>(
      key: ValueKey('period-$_period'),
      initialValue: current,
      isExpanded: true,
      menuMaxHeight: 320,
      decoration: InputDecoration(labelText: _period == 'quarter' ? tr('ledger_review_choose_quarter') : (_period == 'year' ? tr('ledger_review_choose_year') : tr('ledger_review_choose_month')), isDense: true),
      items: [for (final d in starts) DropdownMenuItem(value: d, child: Text(_periodName(d)))],
      onChanged: (d) {
        if (d != null) setState(() => _anchor = d);
      },
    );
  }

  Widget _summary(MonovaColors c, List<MoneyEntry> entries) {
    final t = _totals(entries);
    final left = t.income - t.spent;
    return Row(
      children: [
        Expanded(child: MonovaStatTile(label: tr('ledger_review_income'), value: money(t.income / 100), color: c.income)),
        const SizedBox(width: 8),
        Expanded(child: MonovaStatTile(label: tr('ledger_review_spent'), value: money(t.spent / 100), color: c.expense)),
        const SizedBox(width: 8),
        Expanded(child: MonovaStatTile(label: tr('ledger_review_left_over'), value: money(left / 100), color: left >= 0 ? c.income : c.expense)),
      ],
    );
  }

  Widget _categoryPie(MonovaColors c, List<MoneyEntry> entries) {
    final isSpent = _tab == 'spent';
    final list = _categories(entries, !isSpent);
    if (list.isEmpty) {
      return Text(isSpent ? trf('ledger_review_nothing_spent', {'period': _periodWord}) : trf('ledger_review_no_income', {'period': _periodWord}), style: TextStyle(color: c.muted));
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
                    PieChartSectionData(value: list[i].value.toDouble(), color: colors[i % colors.length], radius: 24, showTitle: false),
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

  Widget _lines(MonovaColors c, List<MoneyEntry> entries) {
    final shown = entries
        .where((e) => _inPeriod(e.date))
        .where((e) => _tab == 'history' || (_tab == 'income' ? e.isIncomeEntry : !e.income))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    if (shown.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(trf('ledger_review_nothing_recorded', {'period': _periodLabel}), style: TextStyle(color: c.muted)),
      );
    }
    return MonovaRecordGroup(
      children: [
        for (final e in shown)
          MonovaRecordRow(
            letter: e.title.isEmpty ? '?' : e.title[0],
            title: e.title,
            subtitle: '${e.category} · ${e.date.day.toString().padLeft(2, '0')}/${e.date.month.toString().padLeft(2, '0')}/${e.date.year}',
            amount: '${e.income ? '+' : '-'} ${money(e.cents / 100)}',
            amountColor: e.income ? c.income : c.expense,
            onTap: () => context.push('/entries'),
          ),
      ],
    );
  }

  /// Income against spending for the six months up to the end of the period.
  Widget _sixMonths(MonovaColors c, List<MoneyEntry> entries) {
    final end = DateTime(_anchor.year, _endMonth);
    final months = [for (var i = 5; i >= 0; i--) DateTime(end.year, end.month - i)];
    final sums = [for (final m in months) _monthTotals(entries, m)];
    var top = 0;
    for (final s in sums) {
      if (s.income > top) top = s.income;
      if (s.spent > top) top = s.spent;
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('ledger_review_six_months'), style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Row(
            children: [
              Container(width: 10, height: 10, color: c.income),
              const SizedBox(width: 4),
              Text(tr('ledger_review_income'), style: TextStyle(color: c.muted, fontSize: 12)),
              const SizedBox(width: 12),
              Container(width: 10, height: 10, color: c.expense),
              const SizedBox(width: 4),
              Text(tr('ledger_review_spent'), style: TextStyle(color: c.muted, fontSize: 12)),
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
                          child: Text('${months[i].month}/${months[i].year % 100}', style: TextStyle(color: c.muted, fontSize: 10)),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < sums.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 3,
                      barRods: [
                        BarChartRodData(toY: sums[i].income / 100, color: c.income, width: 9, borderRadius: BorderRadius.circular(3)),
                        BarChartRodData(toY: sums[i].spent / 100, color: c.expense, width: 9, borderRadius: BorderRadius.circular(3)),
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

  ({int income, int spent}) _monthTotals(List<MoneyEntry> entries, DateTime m) {
    var income = 0;
    var spent = 0;
    for (final e in entries) {
      if (e.date.year != m.year || e.date.month != m.month) continue;
      if (e.isLoanReceipt) continue;
      if (e.isIncomeEntry) {
        income += e.cents;
      } else {
        spent += e.cents;
      }
    }
    return (income: income, spent: spent);
  }
}
