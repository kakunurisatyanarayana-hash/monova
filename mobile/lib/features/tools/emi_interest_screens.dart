import 'package:flutter/material.dart';

import '../../core/calc_ui.dart';
import '../../core/finance_calc.dart';
import '../../core/format.dart';
import '../../core/theme.dart';

/// EMI calculator, in the same look as the loan calculator: a big amount, sliders for rate and tenure,
/// the EMI result card and the loan details. The maths is FinanceCalc.emi, unchanged.
class EmiCalculatorScreen extends StatefulWidget {
  const EmiCalculatorScreen({super.key});

  @override
  State<EmiCalculatorScreen> createState() => _EmiCalculatorScreenState();
}

class _EmiCalculatorScreenState extends State<EmiCalculatorScreen> {
  static const _defaultAmount = '1000000';
  static const _defaultRate = 8.5;
  static const _defaultMonths = 240;

  final _principal = TextEditingController(text: _defaultAmount);
  double _rate = _defaultRate;
  int _months = _defaultMonths;

  @override
  void dispose() {
    _principal.dispose();
    super.dispose();
  }

  double get _amount => double.tryParse(_principal.text.replaceAll(',', '').trim()) ?? 0;

  /// The EMI for the inputs, or null with a message when they cannot be used.
  ({EmiResult? result, String? error}) _compute() {
    if (_amount <= 0) return (result: null, error: 'Type the loan amount.');
    try {
      return (result: FinanceCalc.emi(principal: _amount, annualRatePercent: _rate, months: _months), error: null);
    } catch (_) {
      return (result: null, error: 'Check the amount, rate and term.');
    }
  }

  void _reset() {
    setState(() {
      _principal.text = _defaultAmount;
      _rate = _defaultRate;
      _months = _defaultMonths;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final calc = _compute();
    final r = calc.result;
    return CalcPage(
      title: 'EMI calculator',
      bottom: CalcButton(label: 'New calculation', outlined: true, onTap: _reset),
      children: [
        CalcBigInput(controller: _principal, label: 'Loan amount', onChanged: () => setState(() {})),
        const SizedBox(height: 12),
        CalcSlider(
          label: 'Interest rate',
          valueText: '${_rate.toStringAsFixed(1)}% a year',
          value: _rate,
          min: 0,
          max: 20,
          divisions: 200,
          minLabel: '0%',
          maxLabel: '20%',
          onChanged: (v) => setState(() => _rate = double.parse(v.toStringAsFixed(1))),
        ),
        const SizedBox(height: 12),
        CalcSlider(
          label: 'Loan tenure',
          valueText: _tenureText(_months),
          value: _months.toDouble(),
          min: 12,
          max: 360,
          divisions: 348,
          minLabel: '1 year',
          maxLabel: '30 years',
          onChanged: (v) => setState(() => _months = v.round()),
        ),
        const SizedBox(height: 16),
        if (r != null) ...[
          CalcSummaryCard(
            title: 'EMI result',
            highlight: ('EMI amount', money(r.emi)),
            rows: [
              ('Total amount', money(r.totalPayable)),
              ('Total interest', money(r.totalInterest)),
            ],
          ),
          const SizedBox(height: 16),
          CalcStatGrid(items: [
            ('Loan amount', money(_amount)),
            ('Interest rate', '${_rate.toStringAsFixed(1)}%'),
            ('Tenure', _tenureText(_months)),
            ('Loan type', 'Reducing balance'),
          ]),
        ] else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
            child: Text(calc.error ?? '', style: TextStyle(color: c.muted)),
          ),
        const SizedBox(height: 16),
        Text('Estimate for planning. Your bank\'s schedule may round differently.', style: TextStyle(color: c.muted, fontSize: 12)),
      ],
    );
  }
}

/// Interest calculator: compound (monthly) or simple, for savings or the cost of a debt.
class InterestCalculatorScreen extends StatefulWidget {
  const InterestCalculatorScreen({super.key});

  @override
  State<InterestCalculatorScreen> createState() => _InterestCalculatorScreenState();
}

class _InterestCalculatorScreenState extends State<InterestCalculatorScreen> {
  final _principal = TextEditingController();
  double _rate = 8;
  int _years = 5;
  bool _compound = true;

  @override
  void dispose() {
    _principal.dispose();
    super.dispose();
  }

  double get _amount => double.tryParse(_principal.text.replaceAll(',', '').trim()) ?? 0;

  ({double interest, double total})? _compute() {
    final p = _amount;
    if (p <= 0) return null;
    if (_compound) {
      final r = FinanceCalc.compound(principal: p, annualRatePercent: _rate, years: _years.toDouble());
      return (interest: r.interest, total: r.amount);
    }
    final interest = FinanceCalc.simpleInterest(principal: p, annualRatePercent: _rate, years: _years.toDouble());
    return (interest: interest, total: p + interest);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final r = _compute();
    return CalcPage(
      title: 'Interest calculator',
      children: [
        SegmentedButton<bool>(
          segments: const [ButtonSegment(value: true, label: Text('Compound (monthly)')), ButtonSegment(value: false, label: Text('Simple'))],
          selected: {_compound},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _compound = s.first),
        ),
        const SizedBox(height: 12),
        CalcBigInput(controller: _principal, label: 'Amount', onChanged: () => setState(() {})),
        const SizedBox(height: 12),
        CalcSlider(
          label: 'Interest rate',
          valueText: '${_rate.toStringAsFixed(1)}% a year',
          value: _rate,
          min: 0,
          max: 30,
          divisions: 300,
          minLabel: '0%',
          maxLabel: '30%',
          onChanged: (v) => setState(() => _rate = double.parse(v.toStringAsFixed(1))),
        ),
        const SizedBox(height: 12),
        CalcSlider(
          label: 'Time',
          valueText: _years == 1 ? '1 year' : '$_years years',
          value: _years.toDouble(),
          min: 1,
          max: 40,
          divisions: 39,
          minLabel: '1 year',
          maxLabel: '40 years',
          onChanged: (v) => setState(() => _years = v.round()),
        ),
        const SizedBox(height: 16),
        if (r != null) ...[
          CalcHeroTile(label: _compound ? 'Interest earned or owed (compound)' : 'Interest earned or owed (simple)', value: money(r.interest)),
          const SizedBox(height: 16),
          CalcStatGrid(items: [
            ('Amount', money(_amount)),
            ('Total after $_years ${_years == 1 ? 'year' : 'years'}', money(r.total)),
            ('Rate', '${_rate.toStringAsFixed(1)}% a year'),
            ('Method', _compound ? 'Compound, monthly' : 'Simple'),
          ]),
        ] else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
            child: Text('Type the amount to see the interest.', style: TextStyle(color: c.muted)),
          ),
      ],
    );
  }
}

String _tenureText(int months) {
  if (months < 12) return '$months months';
  final years = months ~/ 12;
  final rest = months % 12;
  if (rest == 0) return years == 1 ? '1 year' : '$years years';
  return '$years years $rest months';
}
