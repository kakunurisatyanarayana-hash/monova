import 'package:flutter/material.dart';

import '../../core/calc_ui.dart';
import '../../core/format.dart';
import '../../core/loan_calc.dart';
import '../../core/theme.dart';
import 'saved_loan_scenarios.dart';

/// Loan calculator, in the same look as the other calculators:
///   Choose your loan -> pick a type -> Input (amount, term, rate, charges, live summary)
///   -> Breakdown (donut, stats, EMI result) -> Amortization (repayment schedule).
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

/// Indexes into [LoanProduct.all].
const _quickLoans = [1, 3, 7];
const _longTermLoans = [0, 2, 4, 5, 6];

String _tenureText(int months) {
  if (months < 12) return '$months months';
  final years = months ~/ 12;
  final rest = months % 12;
  if (rest == 0) return years == 1 ? '1 year' : '$years years';
  return '$years years $rest months';
}

double _parse(String text) => double.tryParse(text.replaceAll(',', '').trim()) ?? 0;

/// Step 1: choose the kind of loan.
class LoanCalculatorScreen extends StatelessWidget {
  const LoanCalculatorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return CalcPage(
      title: 'Loan calculator',
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(gradient: c.hero, borderRadius: BorderRadius.circular(22)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Choose your loan', style: TextStyle(color: c.onAccent, fontSize: 24, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('Pick the kind of loan. Its typical rate, term and fee fill in, and you can change every one of them.',
                  style: TextStyle(color: c.onAccent.withValues(alpha: 0.9))),
            ],
          ),
        ),
        const SizedBox(height: 16),
        CalcChoiceCard(
          icon: Icons.bolt_rounded,
          title: 'Quick loans',
          text: 'Personal, two-wheeler and gold loans. Short, fast repayments.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoanTypeListScreen(title: 'Quick loans', indexes: _quickLoans))),
        ),
        const SizedBox(height: 12),
        CalcChoiceCard(
          icon: Icons.stacked_bar_chart_rounded,
          title: 'Long-term loans',
          text: 'Home, car, education, business and property loans.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoanTypeListScreen(title: 'Long-term loans', indexes: _longTermLoans))),
        ),
        const SizedBox(height: 12),
        CalcChoiceCard(
          icon: Icons.compare_arrows_rounded,
          title: 'Compare all loan types',
          text: 'See the EMI and total interest for every type at one amount.',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoanCompareScreen())),
        ),
        const SizedBox(height: 16),
        Text(
          'Estimates only. Rates and fees are indicative, from public listings checked in November 2026. Verify with the lender before you sign.',
          style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }
}

/// Step 1b: the loan types in one group.
class LoanTypeListScreen extends StatelessWidget {
  const LoanTypeListScreen({super.key, required this.title, required this.indexes});

  final String title;
  final List<int> indexes;

  @override
  Widget build(BuildContext context) {
    return CalcPage(
      title: title,
      children: [
        for (final i in indexes)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: CalcChoiceCard(
              icon: _iconFor(LoanProduct.all[i].icon),
              title: LoanProduct.all[i].name,
              text: '${LoanProduct.all[i].ratePercent}% a year · ${_tenureText(LoanProduct.all[i].tenureMonths)} · fee ${LoanProduct.all[i].processingFeePercent}%',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LoanInputScreen(productIndex: i))),
            ),
          ),
      ],
    );
  }
}

/// Step 2: the inputs, with a live estimate.
class LoanInputScreen extends StatefulWidget {
  const LoanInputScreen({super.key, required this.productIndex, this.snapshot});

  final int productIndex;
  final Map<String, dynamic>? snapshot;

  @override
  State<LoanInputScreen> createState() => _LoanInputScreenState();
}

class _LoanInputScreenState extends State<LoanInputScreen> {
  late int _product;
  final _amount = TextEditingController();
  final _processing = TextEditingController();
  final _services = TextEditingController(text: '0');
  final _other = TextEditingController(text: '0');
  late double _rate;
  late int _months;
  bool _gst = true;

  @override
  void initState() {
    super.initState();
    _product = widget.productIndex;
    _applyProduct(_product);
    if (widget.snapshot != null) _load(widget.snapshot!);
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
    _rate = p.ratePercent;
    _months = p.tenureMonths;
    _processing.text = '${p.processingFeePercent}';
  }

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

  ({LoanResult? result, String? error}) _compute() {
    final principal = _parse(_amount.text);
    if (principal <= 0) return (result: null, error: 'Type the loan amount to see the estimate.');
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

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final p = LoanProduct.all[_product];
    final calc = _compute();
    final r = calc.result;
    final longerThanUsual = _months > p.maxTenureMonths;

    return CalcPage(
      title: p.name,
      bottom: CalcButton(
        label: 'Calculate',
        onTap: r == null
            ? null
            : () async {
                final loaded = await Navigator.of(context).push<Map<String, dynamic>>(
                  MaterialPageRoute(builder: (_) => LoanBreakdownScreen(result: r, product: p, snapshot: _snapshot(), months: _months, rate: _rate, amount: _parse(_amount.text))),
                );
                if (loaded != null && mounted) setState(() => _load(loaded));
              },
      ),
      children: [
        CalcBigInput(controller: _amount, label: 'Loan amount', onChanged: () => setState(() {})),
        const SizedBox(height: 12),
        CalcSlider(
          label: 'Loan term',
          valueText: _tenureText(_months),
          value: _months.toDouble(),
          min: 6,
          max: p.maxTenureMonths.toDouble(),
          divisions: p.maxTenureMonths - 6,
          minLabel: '6 months',
          maxLabel: _tenureText(p.maxTenureMonths),
          onChanged: (v) => setState(() => _months = v.round()),
        ),
        if (longerThanUsual)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('${p.name} usually runs up to ${_tenureText(p.maxTenureMonths)}. Check with the lender.', style: TextStyle(color: c.warning, fontSize: 12)),
          ),
        const SizedBox(height: 12),
        CalcSlider(
          label: 'Interest rate',
          valueText: '${_rate.toStringAsFixed(2)}% a year',
          value: _rate,
          min: 0,
          max: 20,
          divisions: 400,
          minLabel: '0%',
          maxLabel: '20%',
          onChanged: (v) => setState(() => _rate = double.parse(v.toStringAsFixed(2))),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 16),
            shape: const Border(),
            title: Text('Charges (optional)', style: TextStyle(fontWeight: FontWeight.w700, color: c.ink)),
            subtitle: Text('Processing fee, documentation, insurance and GST', style: TextStyle(color: c.muted, fontSize: 12)),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              _numberField(_processing, 'Processing fee', suffix: '%'),
              _numberField(_services, 'Documentation, valuation and legal', prefix: '₹ '),
              _numberField(_other, 'Insurance and stamp duty (no GST)', prefix: '₹ '),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _gst,
                onChanged: (v) => setState(() => _gst = v),
                title: const Text('18% GST on service fees'),
                subtitle: Text('Interest and stamp duty carry no GST.', style: TextStyle(color: c.muted, fontSize: 12)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (r != null)
          CalcSummaryCard(
            title: 'Estimate',
            highlight: ('Monthly EMI', money(r.emi)),
            rows: [
              ('Total interest', money(r.totalInterest)),
              ('Upfront charges', money(r.upfrontCharges)),
              ('Total you pay back', money(r.totalCost)),
              ('Effective rate (APR)', '${r.effectiveAnnualRatePercent.toStringAsFixed(2)}%'),
            ],
          )
        else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
            child: Text(calc.error ?? '', style: TextStyle(color: c.muted)),
          ),
        const SizedBox(height: 16),
        SavedLoanScenarios(snapshot: _snapshot, onLoad: (s) => setState(() => _load(s))),
        const SizedBox(height: 8),
        Text(p.note, style: TextStyle(color: c.muted, fontSize: 11, height: 1.4)),
      ],
    );
  }

  Widget _numberField(TextEditingController controller, String label, {String? prefix, String? suffix}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label, prefixText: prefix, suffixText: suffix),
          onChanged: (_) => setState(() {}),
        ),
      );
}

/// Step 3: the breakdown, with the donut, stats and the EMI result.
class LoanBreakdownScreen extends StatelessWidget {
  const LoanBreakdownScreen({super.key, required this.result, required this.product, required this.snapshot, required this.months, required this.rate, required this.amount});

  final LoanResult result;
  final LoanProduct product;
  final Map<String, dynamic> snapshot;
  final int months;
  final double rate;
  final double amount;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final r = result;
    return CalcPage(
      title: 'Breakdown',
      bottom: Row(
        children: [
          Expanded(child: CalcButton(label: 'New calculation', outlined: true, onTap: () => Navigator.of(context).pop())),
        ],
      ),
      children: [
        CalcDonut(
          parts: [
            (amount, c.accentStart, 'Loan amount'),
            (r.totalInterest, c.warning, 'Interest'),
            (r.upfrontCharges, c.expense, 'Charges'),
          ],
          centerLabel: 'Total payable',
          centerValue: money(r.totalCost),
        ),
        const SizedBox(height: 20),
        CalcStatGrid(items: [
          ('Loan amount', money(amount)),
          ('Loan term', _tenureText(months)),
          ('Interest rate', '${rate.toStringAsFixed(2)}%'),
          ('Monthly payable', money(r.emi)),
          ('Total interest', money(r.totalInterest)),
          ('Loan payable', money(amount + r.totalInterest)),
        ]),
        const SizedBox(height: 16),
        CalcSummaryCard(
          title: 'EMI result',
          highlight: ('EMI amount', money(r.emi)),
          rows: [
            ('Total amount', money(r.totalCost)),
            ('Total interest', money(r.totalInterest)),
            ('Net amount you receive', money(r.netDisbursed)),
          ],
        ),
        const SizedBox(height: 16),
        CalcButton(
          label: 'View amortization',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LoanScheduleScreen(result: r, title: product.name))),
        ),
        const SizedBox(height: 10),
        CalcButton(
          label: 'Save calculation',
          outlined: true,
          onTap: () => Navigator.of(context).pop(snapshot),
        ),
        const SizedBox(height: 10),
        Text('Saving returns you to the inputs, where the calculation is kept with the saved list.', style: TextStyle(color: c.muted, fontSize: 12)),
      ],
    );
  }
}

/// Step 4: the repayment schedule, yearly or monthly.
class LoanScheduleScreen extends StatefulWidget {
  const LoanScheduleScreen({super.key, required this.result, required this.title});

  final LoanResult result;
  final String title;

  @override
  State<LoanScheduleScreen> createState() => _LoanScheduleScreenState();
}

class _LoanScheduleScreenState extends State<LoanScheduleScreen> {
  bool _monthly = false;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final r = widget.result;
    final years = <int, List<LoanScheduleRow>>{};
    for (final row in r.schedule) {
      years.putIfAbsent((row.month - 1) ~/ 12 + 1, () => []).add(row);
    }
    return CalcPage(
      title: 'Amortization',
      children: [
        Text(widget.title, style: TextStyle(color: c.muted)),
        const SizedBox(height: 10),
        SegmentedButton<bool>(
          segments: const [ButtonSegment(value: false, label: Text('Yearly')), ButtonSegment(value: true, label: Text('Monthly'))],
          selected: {_monthly},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _monthly = s.first),
        ),
        const SizedBox(height: 12),
        if (!_monthly)
          for (final y in years.entries)
            _row(c, 'Year ${y.key}', 'Interest ${money(y.value.fold<double>(0, (a, b) => a + b.interest))} · Principal ${money(y.value.fold<double>(0, (a, b) => a + b.principal))}', 'Balance ${money(y.value.last.balance)}')
        else ...[
          for (final row in r.schedule.take(120))
            _row(c, 'Month ${row.month} · EMI ${money(row.emi)}', 'Interest ${money(row.interest)} · Principal ${money(row.principal)}', 'Balance ${money(row.balance)}'),
          if (r.schedule.length > 120)
            Text('Showing the first 120 months. The last month closes the loan at ${money(r.schedule.last.balance)}.', style: TextStyle(color: c.muted, fontSize: 12)),
        ],
      ],
    );
  }

  Widget _row(MonovaColors c, String title, String subtitle, String trailing) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: c.ink)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: c.muted, fontSize: 12)),
                ],
              ),
            ),
            Text(trailing, style: TextStyle(color: c.muted, fontSize: 12)),
          ],
        ),
      );
}

/// All loan types at one amount, each one a card with its EMI and total interest.
class LoanCompareScreen extends StatefulWidget {
  const LoanCompareScreen({super.key});

  @override
  State<LoanCompareScreen> createState() => _LoanCompareScreenState();
}

class _LoanCompareScreenState extends State<LoanCompareScreen> {
  final _amount = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final amount = _parse(_amount.text);
    final rows = amount > 0 ? LoanCalculator.compareAll(amount) : const [];
    return CalcPage(
      title: 'Compare loan types',
      children: [
        CalcBigInput(controller: _amount, label: 'Loan amount', onChanged: () => setState(() {})),
        const SizedBox(height: 14),
        if (amount <= 0) Text('Type an amount to compare every loan type.', style: TextStyle(color: context.monova.muted)),
        for (var i = 0; i < rows.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: CalcChoiceCard(
              icon: _iconFor(rows[i].product.icon),
              title: rows[i].product.name,
              text: 'EMI ${money(rows[i].result.emi)} · interest ${money(rows[i].result.totalInterest)} · APR ${rows[i].result.effectiveAnnualRatePercent.toStringAsFixed(2)}%',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LoanInputScreen(productIndex: LoanProduct.all.indexOf(rows[i].product)))),
            ),
          ),
      ],
    );
  }
}
