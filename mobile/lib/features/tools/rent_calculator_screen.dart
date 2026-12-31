import 'package:material_ui/material_ui.dart';

import '../../core/calc_ui.dart';
import '../../core/date_calc.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';

/// Rent over a lease with a yearly increase: total rent, the rent at the end, the deposit, and each year.
class RentCalculatorScreen extends StatefulWidget {
  const RentCalculatorScreen({super.key, this.initialParams});
  final Map<String, dynamic>? initialParams;

  @override
  State<RentCalculatorScreen> createState() => _RentCalculatorScreenState();
}

class _RentCalculatorScreenState extends State<RentCalculatorScreen> {
  final _rent = TextEditingController();
  final _term = TextEditingController(text: '11');
  final _deposit = TextEditingController();
  double _increase = 5;
  TermUnit _unit = TermUnit.months;
  DateTime? _start;

  @override
  void didUpdateWidget(covariant RentCalculatorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialParams != oldWidget.initialParams &&
        widget.initialParams != null) {
      _applyInitialParams(widget.initialParams);
    }
  }

  @override
  void initState() {
    super.initState();
    _applyInitialParams(widget.initialParams);
  }

  void _applyInitialParams(Map<String, dynamic>? p) {
    if (p == null) return;
    if (p['monthlyRent'] is num) _rent.text = '${p['monthlyRent']}';
    if (p['tenure'] is num) _term.text = '${p['tenure']}';
    if (p['deposit'] is num) _deposit.text = '${p['deposit']}';
    _increase = (p['annualIncreasePercent'] as num? ?? 0).toDouble();
    _unit = p['termUnit'] == 'years' ? TermUnit.years : TermUnit.months;
    if (p['startDate'] is String) _start = DateTime.tryParse(p['startDate']);
  }

  @override
  void dispose() {
    for (final t in [_rent, _term, _deposit]) {
      t.dispose();
    }
    super.dispose();
  }

  double _num(String s) => double.tryParse(s.replaceAll(',', '').trim()) ?? 0;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final rent = _num(_rent.text);
    final termValue = _num(_term.text);
    final deposit = _num(_deposit.text);

    RentResult? result;
    String? hint;
    // Limits keep a pasted or typed huge number from building thousands of rows.
    if (rent <= 0 || !rent.isFinite) {
      hint = tr('fin_rent_hint_monthly');
    } else if (termValue <= 0 || !termValue.isFinite || termValue > 1200) {
      hint = tr('fin_rent_hint_length');
    } else {
      try {
        result = RentCalc.calculate(
          monthlyRent: rent,
          yearlyIncreasePercent: _increase,
          months: DateCalc.termToMonths(termValue, _unit),
        );
      } on ArgumentError catch (e) {
        hint = '${e.message}';
      }
    }

    return CalcPage(
      title: tr('fin_rent_title'),
      children: [
        if (result != null) ...[
          CalcHeroTile(
            label: tr('fin_rent_total'),
            value: money(result.totalRent),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(
              trf('fin_rent_at_end', {
                'amount': money(result.finalMonthlyRent),
              }),
              style: TextStyle(color: c.muted, fontWeight: FontWeight.w600),
            ),
          ),
        ],
        // Keyed so the input keeps focus when the result block above appears or disappears.
        CalcCard(
          key: const ValueKey('rent-lease-card'),
          title: tr('fin_rent_lease'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CalcBigInput(
                controller: _rent,
                label: tr('fin_rent_monthly'),
                onChanged: () => setState(() {}),
              ),
              const SizedBox(height: 14),
              CalcSlider(
                label: tr('fin_rent_increase'),
                valueText: '${_increase.toStringAsFixed(1)}%',
                value: _increase,
                min: 0,
                max: 15,
                divisions: 150,
                minLabel: '0%',
                maxLabel: '15%',
                onChanged: (v) => setState(
                  () => _increase = double.parse(v.toStringAsFixed(1)),
                ),
              ),
              const SizedBox(height: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _term,
                    keyboardType: TextInputType.number,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                    decoration: InputDecoration(
                      labelText: tr('fin_rent_length'),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  CalcSwitch<TermUnit>(
                    value: _unit,
                    options: [
                      (TermUnit.months, tr('fin_months')),
                      (TermUnit.years, tr('fin_rent_years')),
                    ],
                    onChanged: (u) => setState(() => _unit = u),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              CalcDateField(
                label: tr('fin_rent_start'),
                value: _start,
                firstYear: 1990,
                clearable: true,
                onChanged: (d) => setState(() => _start = d),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _deposit,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  label: MonovaFieldLabel(tr('fin_rent_deposit_opt')),
                  prefixText: '₹ ',
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
        if (hint != null)
          CalcCard(
            child: Text(hint, style: TextStyle(color: c.muted)),
          ),
        if (result != null) ...[
          CalcStatGrid(
            items: [
              (
                tr('fin_rent_length'),
                trf('fin_rent_n_months', {'n': result.months}),
              ),
              (
                tr('fin_rent_ends'),
                _start == null
                    ? tr('fin_rent_set_start')
                    : dayLabel(DateCalc.termEnd(_start!, termValue, _unit)),
              ),
              (tr('fin_rent_deposit'), deposit > 0 ? money(deposit) : '-'),
              (
                tr('fin_rent_plus_deposit'),
                deposit > 0
                    ? money(result.totalRent + deposit)
                    : money(result.totalRent),
              ),
            ],
          ),
          const SizedBox(height: 12),
          CalcCard(
            title: tr('fin_rent_year_by_year'),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Column(
              children: [
                for (final y in result.years)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                trf('fin_rent_year_n', {'n': y.year}),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: c.ink,
                                ),
                              ),
                              Text(
                                trf('fin_rent_per_month', {
                                  'amount': money(y.monthlyRent),
                                }),
                                style: TextStyle(color: c.muted, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          money(y.yearTotal),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: c.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
