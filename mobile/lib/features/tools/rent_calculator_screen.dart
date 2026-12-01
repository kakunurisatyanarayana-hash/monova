import 'package:flutter/material.dart';

import '../../core/calc_ui.dart';
import '../../core/date_calc.dart';
import '../../core/format.dart';
import '../../core/theme.dart';

/// Rent over a lease with a yearly increase: total rent, the rent at the end, the deposit, and each year.
class RentCalculatorScreen extends StatefulWidget {
  const RentCalculatorScreen({super.key});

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
    if (rent <= 0) {
      hint = 'Type the monthly rent to see the total.';
    } else if (termValue <= 0) {
      hint = 'Type the lease length.';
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
      title: 'Rent calculator',
      children: [
        if (result != null) ...[
          CalcHeroTile(label: 'Total rent for the lease', value: money(result.totalRent)),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text('Rent at the end: ${money(result.finalMonthlyRent)} a month', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
          ),
        ],
        CalcCard(
          title: 'Lease',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CalcBigInput(controller: _rent, label: 'Monthly rent', onChanged: () => setState(() {})),
              const SizedBox(height: 14),
              CalcSlider(
                label: 'Increase every year',
                valueText: '${_increase.toStringAsFixed(1)}%',
                value: _increase,
                min: 0,
                max: 15,
                divisions: 150,
                minLabel: '0%',
                maxLabel: '15%',
                onChanged: (v) => setState(() => _increase = double.parse(v.toStringAsFixed(1))),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _term,
                      keyboardType: TextInputType.number,
                      style: TextStyle(fontWeight: FontWeight.w700, color: c.ink),
                      decoration: const InputDecoration(labelText: 'Lease length', isDense: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  CalcSwitch<TermUnit>(
                    value: _unit,
                    options: const [(TermUnit.months, 'Months'), (TermUnit.years, 'Years')],
                    onChanged: (u) => setState(() => _unit = u),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              CalcDateField(label: 'Lease start (optional)', value: _start, firstYear: 1990, clearable: true, onChanged: (d) => setState(() => _start = d)),
              const SizedBox(height: 14),
              TextField(
                controller: _deposit,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Security deposit (optional)', prefixText: '₹ ', isDense: true),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
        if (hint != null)
          CalcCard(child: Text(hint, style: TextStyle(color: c.muted))),
        if (result != null) ...[
          CalcStatGrid(items: [
            ('Lease length', '${result.months} months'),
            ('Ends on', _start == null ? 'Set a start date' : dayLabel(DateCalc.termEnd(_start!, termValue, _unit))),
            ('Security deposit', deposit > 0 ? money(deposit) : '-'),
            ('Rent plus deposit', deposit > 0 ? money(result.totalRent + deposit) : money(result.totalRent)),
          ]),
          const SizedBox(height: 12),
          CalcCard(
            title: 'Year by year',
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
                              Text('Year ${y.year}', style: TextStyle(fontWeight: FontWeight.w700, color: c.ink)),
                              Text('${money(y.monthlyRent)} a month', style: TextStyle(color: c.muted, fontSize: 12)),
                            ],
                          ),
                        ),
                        Text(money(y.yearTotal), style: TextStyle(fontWeight: FontWeight.w800, color: c.ink)),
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
