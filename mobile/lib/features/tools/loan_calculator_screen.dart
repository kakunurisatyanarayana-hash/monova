import 'package:flutter/material.dart';

import '../../core/calc_ui.dart';
import '../../core/format.dart';
import '../../core/loan_calc.dart';
import '../../core/theme.dart';
import 'saved_loan_scenarios.dart';

/// Loan calculator on one page. Pick a loan type from the row at the top; the inputs, the EMI result,
/// the comparison of every loan type and the repayment schedule are all on this page, in compact rows.
/// The loan maths is in core/loan_calc.dart and is not changed here.

IconData _iconFor(String key) => switch (key) {
      'home' => Icons.home_rounded,
      'person' => Icons.person_rounded,
      'car' => Icons.directions_car_rounded,
      'bike' => Icons.two_wheeler_rounded,
      'school' => Icons.school_rounded,
      'business' => Icons.business_center_rounded,
      'property' => Icons.apartment_rounded,
      'gold' => Icons.monetization_on_rounded,
      _ => Icons.account_balance_rounded,
    };

String _tenureShort(int months) {
  if (months < 12) return '$months mo';
  final years = months ~/ 12;
  final rest = months % 12;
  if (rest == 0) return '$years yr';
  return '$years yr $rest mo';
}

String _tenureText(int months) {
  if (months < 12) return '$months months';
  final years = months ~/ 12;
  final rest = months % 12;
  if (rest == 0) return years == 1 ? '1 year' : '$years years';
  return '$years years $rest months';
}

double _parse(String text) => double.tryParse(text.replaceAll(',', '').trim()) ?? 0;

class LoanCalculatorScreen extends StatefulWidget {
  const LoanCalculatorScreen({super.key});

  @override
  State<LoanCalculatorScreen> createState() => _LoanCalculatorScreenState();
}

class _LoanCalculatorScreenState extends State<LoanCalculatorScreen> {
  int _product = 0;
  final _amount = TextEditingController();
  final _processing = TextEditingController();
  final _services = TextEditingController(text: '0');
  final _other = TextEditingController(text: '0');
  double _rate = 0;
  int _months = 12;
  bool _gst = true;
  bool _monthly = false;

  @override
  void initState() {
    super.initState();
    _applyProduct(_product);
  }

  @override
  void dispose() {
    for (final t in [_amount, _processing, _services, _other]) {
      t.dispose();
    }
    super.dispose();
  }

  void _applyProduct(int index) {
    final p = LoanProduct.all[index];
    _product = index;
    _rate = p.ratePercent;
    _months = p.tenureMonths;
    _processing.text = '${p.processingFeePercent}';
  }

  void _pickProduct(int index) => setState(() => _applyProduct(index));

  ({LoanResult? result, String? error}) _compute() {
    final principal = _parse(_amount.text);
    if (principal <= 0) return (result: null, error: 'Type the loan amount to see the EMI and the comparison.');
    final processing = _parse(_processing.text);
    final services = _parse(_services.text);
    final other = _parse(_other.text);
    if (processing < 0 || services < 0 || other < 0) return (result: null, error: 'Fees must be zero or positive.');
    try {
      final r = LoanCalculator.calculate(LoanInput(
        principal: principal,
        annualRatePercent: _rate,
        tenureMonths: _months,
        charges: LoanCharges(
          processingFeePercent: processing,
          documentationFee: services,
          insurancePremium: other,
          applyGstOnServiceFees: _gst,
        ),
      ));
      return (result: r, error: null);
    } catch (_) {
      return (result: null, error: 'Check the inputs and try again.');
    }
  }

  Map<String, dynamic> _snapshot() => {
        'product': _product,
        'amount': _amount.text,
        'rate': _rate,
        'months': _months,
        'processing': _processing.text,
        'services': _services.text,
        'other': _other.text,
        'gst': _gst,
      };

  void _load(Map<String, dynamic> s) {
    _product = ((s['product'] as num?)?.toInt() ?? _product).clamp(0, LoanProduct.all.length - 1);
    _amount.text = '${s['amount'] ?? ''}';
    _rate = (s['rate'] as num?)?.toDouble() ?? _rate;
    _months = (s['months'] as num?)?.toInt() ?? _months;
    _processing.text = '${s['processing'] ?? ''}';
    _services.text = '${s['services'] ?? '0'}';
    _other.text = '${s['other'] ?? '0'}';
    _gst = s['gst'] != false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final p = LoanProduct.all[_product];
    final calc = _compute();
    final r = calc.result;
    final amount = _parse(_amount.text);

    return CalcPage(
      title: 'Loan calculator',
      children: [
        _section(c, 'Loan type', _typeRow(c)),
        const SizedBox(height: 10),
        _section(c, 'Loan details', _inputs(c, p)),
        const SizedBox(height: 10),
        if (r != null) ...[
          _resultCard(c, r, amount),
          const SizedBox(height: 10),
          _section(c, 'Compare all loan types at ${money(amount)}', _comparison(c, amount)),
          const SizedBox(height: 10),
          _scheduleCard(c, r),
        ] else
          _hint(c, calc.error ?? ''),
        const SizedBox(height: 10),
        SavedLoanScenarios(snapshot: _snapshot, onLoad: (s) => setState(() => _load(s))),
        const SizedBox(height: 10),
        Text('${p.note} Estimates only. Verify with the lender before you sign.', style: TextStyle(color: c.muted, fontSize: 11, height: 1.4)),
      ],
    );
  }

  /// One line of loan types, scrolled sideways, so the page stays short.
  Widget _typeRow(MonovaColors c) => SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (var i = 0; i < LoanProduct.all.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  avatar: Icon(_iconFor(LoanProduct.all[i].icon), size: 18, color: i == _product ? c.onAccent : c.accentStart),
                  label: Text(LoanProduct.all[i].name),
                  selected: i == _product,
                  selectedColor: c.accentStart,
                  labelStyle: TextStyle(color: i == _product ? c.onAccent : c.ink, fontWeight: FontWeight.w600),
                  onSelected: (_) => _pickProduct(i),
                ),
              ),
          ],
        ),
      );

  Widget _inputs(MonovaColors c, LoanProduct p) {
    final longerThanUsual = _months > p.maxTenureMonths;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.ink),
          decoration: const InputDecoration(labelText: 'Loan amount', prefixText: '₹ ', isDense: true),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        _slider(
          c,
          'Loan term',
          _tenureText(_months),
          _months.toDouble(),
          6,
          p.maxTenureMonths.toDouble(),
          p.maxTenureMonths - 6,
          (v) => setState(() => _months = v.round()),
        ),
        if (longerThanUsual)
          Text('${p.name} usually runs up to ${_tenureText(p.maxTenureMonths)}. Check with the lender.', style: TextStyle(color: c.warning, fontSize: 11)),
        _slider(
          c,
          'Interest rate',
          '${_rate.toStringAsFixed(2)}% a year',
          _rate,
          0,
          20,
          400,
          (v) => setState(() => _rate = double.parse(v.toStringAsFixed(2))),
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          title: Text('Charges (optional)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.ink)),
          childrenPadding: const EdgeInsets.only(bottom: 4),
          children: [
            _numberField(c, _processing, 'Processing fee', suffix: '%'),
            _numberField(c, _services, 'Documentation, valuation and legal', prefix: '₹ '),
            _numberField(c, _other, 'Insurance and stamp duty (no GST)', prefix: '₹ '),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _gst,
              onChanged: (v) => setState(() => _gst = v),
              title: const Text('18% GST on service fees', style: TextStyle(fontSize: 14)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _slider(MonovaColors c, String label, String value, double v, double min, double max, int divisions, ValueChanged<double> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: TextStyle(color: c.muted, fontSize: 13, fontWeight: FontWeight.w600))),
            Text(value, style: TextStyle(color: c.ink, fontSize: 14, fontWeight: FontWeight.w800)),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
            activeTrackColor: c.accentStart,
            inactiveTrackColor: c.border,
            thumbColor: c.accentStart,
          ),
          child: Slider(value: v.clamp(min, max), min: min, max: max, divisions: divisions, onChanged: onChanged),
        ),
      ],
    );
  }

  Widget _numberField(MonovaColors c, TextEditingController controller, String label, {String? prefix, String? suffix}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label, prefixText: prefix, suffixText: suffix, isDense: true),
          onChanged: (_) => setState(() {}),
        ),
      );

  /// The result: EMI in one line, and a small donut with the totals beside it.
  Widget _resultCard(MonovaColors c, LoanResult r, double amount) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(gradient: c.hero, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Monthly EMI', style: TextStyle(color: c.onAccent.withValues(alpha: 0.9), fontWeight: FontWeight.w700, fontSize: 13)),
                    Text(money(r.emi), style: TextStyle(color: c.onAccent, fontSize: 28, fontWeight: FontWeight.w800)),
                    Text('APR ${r.effectiveAnnualRatePercent.toStringAsFixed(2)}% · ${_tenureShort(_months)}',
                        style: TextStyle(color: c.onAccent.withValues(alpha: 0.9), fontSize: 12)),
                  ],
                ),
              ),
              CalcDonut(
                size: 104,
                showLegend: false,
                parts: [
                  (amount, c.onAccent, 'Loan'),
                  (r.totalInterest, c.warning, 'Interest'),
                  (r.upfrontCharges, c.expense, 'Charges'),
                ],
                centerLabel: 'Total',
                centerValue: money(r.totalCost),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _resultLine(c, 'Loan amount', money(amount)),
          _resultLine(c, 'Total interest', money(r.totalInterest)),
          _resultLine(c, 'Upfront charges', money(r.upfrontCharges)),
          _resultLine(c, 'Net amount you receive', money(r.netDisbursed)),
          _resultLine(c, 'Total you pay back', money(r.totalCost), bold: true),
        ],
      ),
    );
  }

  Widget _resultLine(MonovaColors c, String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(child: Text(label, style: TextStyle(color: c.onAccent.withValues(alpha: 0.92), fontSize: 13, fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
            Text(value, style: TextStyle(color: c.onAccent, fontSize: 13, fontWeight: bold ? FontWeight.w800 : FontWeight.w700)),
          ],
        ),
      );

  /// Every loan type at this amount, one dense row each. Tap a row to use that loan type.
  Widget _comparison(MonovaColors c, double amount) {
    final rows = amount > 0 ? LoanCalculator.compareAll(amount) : const [];
    if (rows.isEmpty) return Text('Type an amount to compare.', style: TextStyle(color: c.muted, fontSize: 13));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Expanded(flex: 5, child: Text('Loan type', style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700))),
              Expanded(flex: 3, child: Text('Rate', textAlign: TextAlign.right, style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700))),
              Expanded(flex: 3, child: Text('EMI', textAlign: TextAlign.right, style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700))),
              Expanded(flex: 3, child: Text('Interest', textAlign: TextAlign.right, style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700))),
            ],
          ),
        ),
        for (final row in rows)
          InkWell(
            onTap: () => _pickProduct(LoanProduct.all.indexOf(row.product)),
            child: Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: LoanProduct.all.indexOf(row.product) == _product ? c.accentStart.withValues(alpha: 0.12) : null,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: Row(
                      children: [
                        Icon(_iconFor(row.product.icon), size: 16, color: c.accentStart),
                        const SizedBox(width: 6),
                        Expanded(child: Text(row.product.name, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.ink, fontSize: 13, fontWeight: FontWeight.w600))),
                      ],
                    ),
                  ),
                  Expanded(flex: 3, child: Text('${row.product.ratePercent}%', textAlign: TextAlign.right, style: TextStyle(color: c.muted, fontSize: 12))),
                  Expanded(flex: 3, child: Text(money(row.result.emi), textAlign: TextAlign.right, style: TextStyle(color: c.ink, fontSize: 12, fontWeight: FontWeight.w700))),
                  Expanded(flex: 3, child: Text(money(row.result.totalInterest), textAlign: TextAlign.right, style: TextStyle(color: c.muted, fontSize: 12))),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// The repayment schedule, folded away until it is wanted.
  Widget _scheduleCard(MonovaColors c, LoanResult r) {
    final years = <int, List<LoanScheduleRow>>{};
    for (final row in r.schedule) {
      years.putIfAbsent((row.month - 1) ~/ 12 + 1, () => []).add(row);
    }
    return _section(
      c,
      'Repayment schedule',
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        childrenPadding: const EdgeInsets.only(bottom: 6),
        title: Text('Show year by year or month by month', style: TextStyle(color: c.muted, fontSize: 13)),
        children: [
          SegmentedButton<bool>(
            segments: const [ButtonSegment(value: false, label: Text('Yearly')), ButtonSegment(value: true, label: Text('Monthly'))],
            selected: {_monthly},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _monthly = s.first),
          ),
          const SizedBox(height: 8),
          if (!_monthly)
            for (final y in years.entries)
              _scheduleRow(c, 'Year ${y.key}', 'Interest ${money(y.value.fold<double>(0, (a, b) => a + b.interest))} · Principal ${money(y.value.fold<double>(0, (a, b) => a + b.principal))}', 'Left ${money(y.value.last.balance)}')
          else ...[
            for (final row in r.schedule.take(120))
              _scheduleRow(c, 'Month ${row.month} · EMI ${money(row.emi)}', 'Interest ${money(row.interest)} · Principal ${money(row.principal)}', 'Left ${money(row.balance)}'),
            if (r.schedule.length > 120)
              Text('Showing the first 120 months. The loan closes at ${money(r.schedule.last.balance)} left.', style: TextStyle(color: c.muted, fontSize: 11)),
          ],
        ],
      ),
    );
  }

  Widget _scheduleRow(MonovaColors c, String title, String subtitle, String trailing) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.ink)),
                  Text(subtitle, style: TextStyle(color: c.muted, fontSize: 11)),
                ],
              ),
            ),
            Text(trailing, style: TextStyle(color: c.muted, fontSize: 11)),
          ],
        ),
      );

  Widget _section(MonovaColors c, String title, Widget child) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: c.ink)),
              const SizedBox(height: 8),
              child,
            ],
          ),
        ),
      );

  Widget _hint(MonovaColors c, String text) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
        child: Text(text, style: TextStyle(color: c.muted, fontSize: 13)),
      );
}
