import 'package:material_ui/material_ui.dart';

import '../../core/calc_ui.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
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
  if (months < 12) return trf('fin_lc_mo', {'n': months});
  final years = months ~/ 12;
  final rest = months % 12;
  if (rest == 0) return trf('fin_lc_yr', {'n': years});
  return trf('fin_lc_yr_mo', {'y': years, 'm': rest});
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

double _parse(String text) =>
    double.tryParse(text.replaceAll(',', '').trim()) ?? 0;

class LoanCalculatorScreen extends StatefulWidget {
  const LoanCalculatorScreen({super.key, this.initialParams});
  final Map<String, dynamic>? initialParams;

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
  void didUpdateWidget(covariant LoanCalculatorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialParams != oldWidget.initialParams &&
        widget.initialParams != null) {
      _applyInitialParams(widget.initialParams);
    }
  }

  void _applyInitialParams(Map<String, dynamic>? p) {
    if (p == null || p.isEmpty) return;
    final product = '${p['product'] ?? ''}'.toLowerCase();
    if (product.isNotEmpty) {
      final index = LoanProduct.all.indexWhere(
        (item) =>
            item.icon == product || item.name.toLowerCase().contains(product),
      );
      if (index >= 0) _applyProduct(index);
    }
    if (p['principal'] is num) _amount.text = '${p['principal']}';
    if (p['rate'] is num) _rate = (p['rate'] as num).toDouble();
    if (p['tenure'] is num) {
      _months = ((p['tenure'] as num) * (p['termUnit'] == 'years' ? 12 : 1))
          .round();
    }
    // Unspoken fees must not be inferred from a loan-product example.
    _processing.text = '${p['processingFee'] ?? 0}';
    _services.text = '${p['serviceFees'] ?? 0}';
    _other.text = '${p['otherCharges'] ?? 0}';
    if (p['gstOnFees'] is bool) _gst = p['gstOnFees'] as bool;
  }

  @override
  void initState() {
    super.initState();
    _applyProduct(_product);
    _applyInitialParams(widget.initialParams);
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
    if (principal <= 0) return (result: null, error: tr('fin_lc_err_amount'));
    final processing = _parse(_processing.text);
    final services = _parse(_services.text);
    final other = _parse(_other.text);
    if (processing < 0 || services < 0 || other < 0) {
      return (result: null, error: tr('fin_lc_err_fees'));
    }
    try {
      final r = LoanCalculator.calculate(
        LoanInput(
          principal: principal,
          annualRatePercent: _rate,
          tenureMonths: _months,
          charges: LoanCharges(
            processingFeePercent: processing,
            documentationFee: services,
            insurancePremium: other,
            applyGstOnServiceFees: _gst,
          ),
        ),
      );
      return (result: r, error: null);
    } catch (_) {
      return (result: null, error: tr('fin_lc_err_inputs'));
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
    _product = ((s['product'] as num?)?.toInt() ?? _product).clamp(
      0,
      LoanProduct.all.length - 1,
    );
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
      title: tr('fin_lc_title'),
      children: [
        _section(c, tr('fin_lc_loan_type'), _typeRow(c)),
        const SizedBox(height: 10),
        _section(c, tr('fin_lc_loan_details'), _inputs(c, p)),
        const SizedBox(height: 10),
        if (r != null) ...[
          _resultCard(c, r, amount),
          const SizedBox(height: 10),
          _section(
            c,
            trf('fin_lc_compare', {'amount': money(amount)}),
            _comparison(c, amount),
          ),
          const SizedBox(height: 10),
          _scheduleCard(c, r),
        ] else
          _hint(c, calc.error ?? ''),
        const SizedBox(height: 10),
        SavedLoanScenarios(
          snapshot: _snapshot,
          onLoad: (s) => setState(() => _load(s)),
        ),
        const SizedBox(height: 10),
        Text(
          '${p.note} ${tr('fin_lc_estimates')}',
          style: TextStyle(color: c.muted, fontSize: 11, height: 1.4),
        ),
      ],
    );
  }

  /// One line of loan types, scrolled sideways, so the page stays short.
  Widget _typeRow(MonovaColors c) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (var i = 0; i < LoanProduct.all.length; i++)
        ChoiceChip(
          avatar: Icon(
            _iconFor(LoanProduct.all[i].icon),
            size: 18,
            color: i == _product ? c.onAccent : c.accentStart,
          ),
          label: Text(LoanProduct.all[i].name),
          selected: i == _product,
          selectedColor: c.accentStart,
          labelStyle: TextStyle(
            color: i == _product ? c.onAccent : c.ink,
            fontWeight: FontWeight.w600,
          ),
          onSelected: (_) => _pickProduct(i),
        ),
    ],
  );

  Widget _inputs(MonovaColors c, LoanProduct p) {
    final longerThanUsual = _months > p.maxTenureMonths;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: c.ink,
          ),
          decoration: InputDecoration(
            labelText: tr('fin_lc_loan_amount'),
            prefixText: '₹ ',
            isDense: true,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        _slider(
          c,
          tr('fin_lc_loan_term'),
          _tenureText(_months),
          _months.toDouble(),
          6,
          p.maxTenureMonths.toDouble(),
          p.maxTenureMonths - 6,
          (v) => setState(() => _months = v.round()),
        ),
        if (longerThanUsual)
          Text(
            trf('fin_lc_usually_up_to', {
              'name': p.name,
              'term': _tenureText(p.maxTenureMonths),
            }),
            style: TextStyle(color: c.warning, fontSize: 11),
          ),
        _slider(
          c,
          tr('fin_lc_interest_rate'),
          trf('fin_lc_rate_year', {'rate': _rate.toStringAsFixed(2)}),
          _rate,
          0,
          20,
          400,
          (v) => setState(() => _rate = double.parse(v.toStringAsFixed(2))),
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          title: Text(
            tr('fin_lc_charges'),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: c.ink,
            ),
          ),
          childrenPadding: const EdgeInsets.only(bottom: 4),
          children: [
            _numberField(c, _processing, tr('fin_lc_processing'), suffix: '%'),
            _numberField(c, _services, tr('fin_lc_doc_fees'), prefix: '₹ '),
            _numberField(c, _other, tr('fin_lc_insurance'), prefix: '₹ '),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _gst,
              onChanged: (v) => setState(() => _gst = v),
              title: Text(
                tr('fin_lc_gst_fees'),
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _slider(
    MonovaColors c,
    String label,
    String value,
    double v,
    double min,
    double max,
    int divisions,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: c.muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Flexible(child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: c.ink,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            )),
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
          child: Slider(
            value: v.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _numberField(
    MonovaColors c,
    TextEditingController controller,
    String label, {
    String? prefix,
    String? suffix,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        prefixText: prefix,
        suffixText: suffix,
        isDense: true,
      ),
      onChanged: (_) => setState(() {}),
    ),
  );

  /// The result: EMI in one line, and a small donut with the totals beside it.
  Widget _resultCard(MonovaColors c, LoanResult r, double amount) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: c.hero,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('fin_lc_monthly_emi'),
                      style: TextStyle(
                        color: c.onAccent.withValues(alpha: 0.9),
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      money(r.emi),
                      style: TextStyle(
                        color: c.onAccent,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      trf('fin_lc_apr_tenure', {
                        'apr': r.effectiveAnnualRatePercent.toStringAsFixed(2),
                        'tenure': _tenureShort(_months),
                      }),
                      style: TextStyle(
                        color: c.onAccent.withValues(alpha: 0.9),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              CalcDonut(
                size: 104,
                showLegend: false,
                parts: [
                  (amount, c.onAccent, tr('fin_lc_part_loan')),
                  (r.totalInterest, c.warning, tr('fin_lc_part_interest')),
                  (r.upfrontCharges, c.expense, tr('fin_lc_part_charges')),
                ],
                centerLabel: tr('fin_lc_total'),
                centerValue: money(r.totalCost),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _resultLine(c, tr('fin_lc_loan_amount'), money(amount)),
          _resultLine(c, tr('fin_lc_total_interest'), money(r.totalInterest)),
          _resultLine(c, tr('fin_lc_upfront'), money(r.upfrontCharges)),
          _resultLine(c, tr('fin_lc_net_received'), money(r.netDisbursed)),
          _resultLine(
            c,
            tr('fin_lc_total_payback'),
            money(r.totalCost),
            bold: true,
          ),
        ],
      ),
    );
  }

  Widget _resultLine(
    MonovaColors c,
    String label,
    String value, {
    bool bold = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: c.onAccent.withValues(alpha: 0.92),
              fontSize: 13,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: c.onAccent,
            fontSize: 13,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  /// Every loan type at this amount, one dense row each. Tap a row to use that loan type.
  Widget _comparison(MonovaColors c, double amount) {
    final rows = amount > 0 ? LoanCalculator.compareAll(amount) : const [];
    if (rows.isEmpty) {
      return Text(
        tr('fin_lc_type_amount_compare'),
        style: TextStyle(color: c.muted, fontSize: 13),
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Expanded(
                flex: 5,
                child: Text(
                  tr('fin_lc_loan_type'),
                  style: TextStyle(
                    color: c.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  tr('fin_lc_col_rate'),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: c.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  tr('fin_lc_col_emi'),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: c.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  tr('fin_lc_part_interest'),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: c.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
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
                color: LoanProduct.all.indexOf(row.product) == _product
                    ? c.accentStart.withValues(alpha: 0.12)
                    : null,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: Row(
                      children: [
                        Icon(
                          _iconFor(row.product.icon),
                          size: 16,
                          color: c.accentStart,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            row.product.name,
                            style: TextStyle(
                              color: c.ink,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      '${row.product.ratePercent}%',
                      textAlign: TextAlign.right,
                      style: TextStyle(color: c.muted, fontSize: 12),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      money(row.result.emi),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      money(row.result.totalInterest),
                      textAlign: TextAlign.right,
                      style: TextStyle(color: c.muted, fontSize: 12),
                    ),
                  ),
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
      tr('fin_lc_schedule'),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        childrenPadding: const EdgeInsets.only(bottom: 6),
        title: Text(
          tr('fin_lc_show_by'),
          style: TextStyle(color: c.muted, fontSize: 13),
        ),
        children: [
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, label: Text(tr('fin_lc_yearly'))),
              ButtonSegment(value: true, label: Text(tr('fin_lc_monthly'))),
            ],
            selected: {_monthly},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _monthly = s.first),
          ),
          const SizedBox(height: 8),
          if (!_monthly)
            for (final y in years.entries)
              _scheduleRow(
                c,
                trf('fin_lc_year_n', {'n': y.key}),
                trf('fin_lc_interest_principal', {
                  'interest': money(
                    y.value.fold<double>(0, (a, b) => a + b.interest),
                  ),
                  'principal': money(
                    y.value.fold<double>(0, (a, b) => a + b.principal),
                  ),
                }),
                trf('fin_lc_left', {'amount': money(y.value.last.balance)}),
              )
          else ...[
            for (final row in r.schedule.take(120))
              _scheduleRow(
                c,
                trf('fin_lc_month_emi', {
                  'n': row.month,
                  'emi': money(row.emi),
                }),
                trf('fin_lc_interest_principal', {
                  'interest': money(row.interest),
                  'principal': money(row.principal),
                }),
                trf('fin_lc_left', {'amount': money(row.balance)}),
              ),
            if (r.schedule.length > 120)
              Text(
                trf('fin_lc_first120', {
                  'amount': money(r.schedule.last.balance),
                }),
                style: TextStyle(color: c.muted, fontSize: 11),
              ),
          ],
        ],
      ),
    );
  }

  Widget _scheduleRow(
    MonovaColors c,
    String title,
    String subtitle,
    String trailing,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: c.ink,
                ),
              ),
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
    decoration: BoxDecoration(
      color: c.raised,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: c.border),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    ),
  );

  Widget _hint(MonovaColors c, String text) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: c.raised,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: c.border),
    ),
    child: Text(text, style: TextStyle(color: c.muted, fontSize: 13)),
  );
}
