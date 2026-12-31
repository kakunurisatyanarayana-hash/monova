import 'package:material_ui/material_ui.dart';

import '../../core/calc_ui.dart';
import '../../core/finance_calc.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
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

  double get _amount =>
      double.tryParse(_principal.text.replaceAll(',', '').trim()) ?? 0;

  /// The EMI for the inputs, or null with a message when they cannot be used.
  ({EmiResult? result, String? error}) _compute() {
    if (_amount <= 0) return (result: null, error: tr('fin_int_err_amount'));
    try {
      return (
        result: FinanceCalc.emi(
          principal: _amount,
          annualRatePercent: _rate,
          months: _months,
        ),
        error: null,
      );
    } catch (_) {
      return (result: null, error: tr('fin_int_err_check'));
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
      title: tr('fin_int_emi_title'),
      bottom: CalcButton(
        label: tr('fin_int_new_calc'),
        outlined: true,
        onTap: _reset,
      ),
      children: [
        CalcBigInput(
          controller: _principal,
          label: tr('fin_lc_loan_amount'),
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: 12),
        CalcSlider(
          label: tr('fin_lc_interest_rate'),
          valueText: trf('fin_lc_rate_year', {
            'rate': _rate.toStringAsFixed(1),
          }),
          value: _rate,
          min: 0,
          max: 20,
          divisions: 200,
          minLabel: '0%',
          maxLabel: '20%',
          onChanged: (v) =>
              setState(() => _rate = double.parse(v.toStringAsFixed(1))),
        ),
        const SizedBox(height: 12),
        CalcSlider(
          label: tr('fin_int_tenure_slider'),
          valueText: _tenureText(_months),
          value: _months.toDouble(),
          min: 12,
          max: 360,
          divisions: 348,
          minLabel: tr('fin_lc_year1'),
          maxLabel: trf('fin_lc_years_n', {'n': 30}),
          onChanged: (v) => setState(() => _months = v.round()),
        ),
        const SizedBox(height: 16),
        if (r != null) ...[
          CalcSummaryCard(
            title: tr('fin_int_emi_result'),
            highlight: (tr('fin_int_emi_amount'), money(r.emi)),
            rows: [
              (tr('fin_int_total_amount'), money(r.totalPayable)),
              (tr('fin_lc_total_interest'), money(r.totalInterest)),
            ],
          ),
          const SizedBox(height: 16),
          CalcStatGrid(
            items: [
              (tr('fin_lc_loan_amount'), money(_amount)),
              (tr('fin_lc_interest_rate'), '${_rate.toStringAsFixed(1)}%'),
              (tr('fin_int_tenure'), _tenureText(_months)),
              (tr('fin_lc_loan_type'), tr('fin_int_reducing')),
            ],
          ),
        ] else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.raised,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.border),
            ),
            child: Text(calc.error ?? '', style: TextStyle(color: c.muted)),
          ),
        const SizedBox(height: 16),
        Text(
          tr('fin_int_estimate_note'),
          style: TextStyle(color: c.muted, fontSize: 12),
        ),
      ],
    );
  }
}

/// Interest calculator: compound (monthly) or simple, for savings or the cost of a debt.
class InterestCalculatorScreen extends StatefulWidget {
  const InterestCalculatorScreen({super.key, this.initialParams});
  final Map<String, dynamic>? initialParams;

  @override
  State<InterestCalculatorScreen> createState() =>
      _InterestCalculatorScreenState();
}

class _InterestCalculatorScreenState extends State<InterestCalculatorScreen> {
  final _principal = TextEditingController();
  double _rate = 8;
  final _duration = TextEditingController(text: '5');
  String _termUnit = 'years';
  String _frequency = 'monthly';
  double get _years =>
      (double.tryParse(_duration.text) ?? 0) / (_termUnit == 'months' ? 12 : 1);
  String get _timeLabel =>
      '${_duration.text} ${_termUnit == 'months' ? tr('fin_months') : trf('fin_lc_years_n', {'n': ''}).trim()}';
  bool _compound = true;

  @override
  void didUpdateWidget(covariant InterestCalculatorScreen oldWidget) {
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
    if (p['principal'] is num) _principal.text = '${p['principal']}';
    if (p['rate'] is num) _rate = (p['rate'] as num).toDouble();
    if (p['tenure'] is num) _duration.text = '${p['tenure']}';
    if (p['termUnit'] is String) _termUnit = p['termUnit'];
    final frequency = p['compounding'];
    if (frequency is String) {
      _compound = frequency != 'simple';
      _frequency = frequency == 'simple' ? 'monthly' : frequency;
    }
  }

  @override
  void dispose() {
    _duration.dispose();
    _principal.dispose();
    super.dispose();
  }

  double get _amount =>
      double.tryParse(_principal.text.replaceAll(',', '').trim()) ?? 0;

  ({double interest, double total})? _compute() {
    final p = _amount;
    if (p <= 0 || _years <= 0) return null;
    if (_compound) {
      final r = FinanceCalc.compound(
        principal: p,
        annualRatePercent: _rate,
        years: _years,
        compoundsPerYear: _frequency == 'yearly'
            ? 1
            : _frequency == 'quarterly'
            ? 4
            : 12,
      );
      return (interest: r.interest, total: r.amount);
    }
    final interest = FinanceCalc.simpleInterest(
      principal: p,
      annualRatePercent: _rate,
      years: _years.toDouble(),
    );
    return (interest: interest, total: p + interest);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final r = _compute();
    return CalcPage(
      title: tr('fin_int_title'),
      children: [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: true, label: Text(tr('fin_int_compound'))),
            ButtonSegment(value: false, label: Text(tr('fin_int_simple'))),
          ],
          selected: {_compound},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _compound = s.first),
        ),
        const SizedBox(height: 12),
        CalcBigInput(
          controller: _principal,
          label: tr('fin_int_amount'),
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: 12),
        CalcSlider(
          label: tr('fin_lc_interest_rate'),
          valueText: trf('fin_lc_rate_year', {
            'rate': _rate.toStringAsFixed(1),
          }),
          value: _rate,
          min: 0,
          max: 30,
          divisions: 300,
          minLabel: '0%',
          maxLabel: '30%',
          onChanged: (v) =>
              setState(() => _rate = double.parse(v.toStringAsFixed(1))),
        ),
        const SizedBox(height: 12),
        CalcBigInput(
          controller: _duration,
          label: tr('fin_int_time'),
          prefix: '',
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: 8),
        CalcSwitch<String>(
          value: _termUnit,
          options: [
            ('months', tr('fin_months')),
            ('years', trf('fin_lc_years_n', {'n': ''}).trim()),
          ],
          onChanged: (v) => setState(() => _termUnit = v),
        ),
        if (_compound)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: DropdownButtonFormField<String>(
              key: ValueKey(_frequency),
              initialValue: _frequency,
              isExpanded: true,
              itemHeight: null,
              decoration: InputDecoration(label: MonovaFieldLabel(tr('trade_compound'))),
              items: [
                DropdownMenuItem(value: 'monthly', child: Text(tr('fee_monthly'))),
                DropdownMenuItem(value: 'quarterly', child: Text(tr('trade_quarter'))),
                DropdownMenuItem(value: 'yearly', child: Text(tr('fin_lc_yearly'))),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _frequency = v);
              },
            ),
          ),
        const SizedBox(height: 16),
        if (r != null) ...[
          CalcHeroTile(
            label: _compound
                ? tr('fin_int_earned_compound')
                : tr('fin_int_earned_simple'),
            value: money(r.interest),
          ),
          const SizedBox(height: 16),
          CalcStatGrid(
            items: [
              (tr('fin_int_amount'), money(_amount)),
              (
                trf('fin_int_total_after', {'time': _timeLabel}),
                money(r.total),
              ),
              (
                tr('fin_int_rate'),
                trf('fin_lc_rate_year', {'rate': _rate.toStringAsFixed(1)}),
              ),
              (
                tr('fin_int_method'),
                _compound ? _frequency : tr('fin_int_simple'),
              ),
            ],
          ),
        ] else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.raised,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.border),
            ),
            child: Text(
              tr('fin_int_type_amount'),
              style: TextStyle(color: c.muted),
            ),
          ),
      ],
    );
  }
}

String _tenureText(int months) {
  if (months < 12) return trf('fin_lc_months_n', {'n': months});
  final years = months ~/ 12;
  final rest = months % 12;
  if (rest == 0) {
    return years == 1
        ? tr('fin_lc_year1')
        : trf('fin_lc_years_n', {'n': years});
  }
  return trf('fin_lc_years_months', {'y': years, 'm': rest});
}
