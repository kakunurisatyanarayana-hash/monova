import 'package:flutter/material.dart';

import '../../core/calc_ui.dart';
import '../../core/format.dart';
import '../../core/income_tax.dart';
import '../../core/theme.dart';

/// Income tax for a salaried person, in the same layout as the other calculators:
/// pick the assessment year and regime, enter the main amounts, open "More options" for deductions, then Calculate.
/// The tax rules are in core/income_tax.dart. This screen only collects the figures and shows the result.
class IncomeTaxScreen extends StatefulWidget {
  const IncomeTaxScreen({super.key});

  @override
  State<IncomeTaxScreen> createState() => _IncomeTaxScreenState();
}

class _IncomeTaxScreenState extends State<IncomeTaxScreen> {
  final Map<String, TextEditingController> _fields = {};
  bool _metro = false;
  bool _newRegime = true;
  bool _calculated = false;
  TaxYear _year = taxYears.first;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctl(String key) => _fields.putIfAbsent(key, () => TextEditingController());

  /// Whole rupees from a field. Blank or unreadable counts as zero.
  int _rupees(String key) => (double.tryParse((_fields[key]?.text ?? '').replaceAll(',', '').trim()) ?? 0).round();

  TaxInputs get _inputs => TaxInputs(
        salary: _rupees('salary'),
        basic: _rupees('basic'),
        hraReceived: _rupees('hra'),
        rentPaid: _rupees('rent'),
        metroCity: _metro,
        otherIncome: _rupees('other'),
        savingsInterest: _rupees('savings'),
        professionalTax: _rupees('pt'),
        employerNps: _rupees('enps'),
        section80c: _rupees('c80'),
        section80d: _rupees('d80'),
        homeLoanInterest: _rupees('home'),
        npsSelf: _rupees('npsSelf'),
        housePropertyIncome: _rupees('house'),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final inputs = _inputs;
    final newR = newRegimeResult(inputs, year: _year);
    final oldR = oldRegimeResult(inputs, year: _year);
    final chosen = _newRegime ? newR : oldR;
    final other = _newRegime ? oldR : newR;
    final hasIncome = inputs.salary + inputs.otherIncome > 0;

    return CalcPage(
      title: 'Income tax calculator',
      children: [
        _header(c),
        CalcCard(
          title: 'Assessment year',
          child: DropdownButtonFormField<TaxYear>(
            initialValue: _year,
            isExpanded: true,
            menuMaxHeight: 260,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: Icon(Icons.calendar_month_rounded, color: c.accentStart),
              border: const OutlineInputBorder(),
            ),
            items: [for (final y in taxYears) DropdownMenuItem(value: y, child: Text(y.label))],
            onChanged: (y) => setState(() => _year = y ?? _year),
          ),
        ),
        CalcCard(
          title: 'Choose tax regime',
          child: Row(
            children: [
              Expanded(
                child: _regimeTile(
                  c,
                  title: 'Old regime',
                  subtitle: 'With exemptions',
                  selected: !_newRegime,
                  onTap: () => setState(() => _newRegime = false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _regimeTile(
                  c,
                  title: 'New regime',
                  subtitle: 'Without exemptions (default)',
                  selected: _newRegime,
                  onTap: () => setState(() => _newRegime = true),
                ),
              ),
            ],
          ),
        ),
        CalcCard(
          title: 'Enter your details',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _iconRow(c, Icons.payments_rounded, 'Gross salary (per year)', 'salary'),
              _iconRow(c, Icons.home_rounded, 'HRA received (per year)', 'hra', optional: true),
              _iconRow(c, Icons.house_siding_rounded, 'Rent paid (per year)', 'rent', optional: true),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                shape: const Border(),
                title: Text('More options (deductions, etc.)', style: TextStyle(color: c.accentStart, fontWeight: FontWeight.w700)),
                childrenPadding: const EdgeInsets.only(bottom: 6),
                children: [
                  _amount(c, 'basic', 'Basic salary per year', helper: 'Used for the HRA and NPS limits'),
                  _amount(c, 'house', 'Income from house property (net)', helper: 'Let-out rent less the 30% standard deduction and municipal tax'),
                  _amount(c, 'other', 'Other income per year', helper: 'Freelance, business profit, dividends, other sources'),
                  _amount(c, 'savings', 'Savings account interest', helper: 'Taxable; up to 10,000 deductible in the old regime (80TTA)'),
                  _amount(c, 'pt', 'Professional tax paid per year', helper: 'Up to 2,500, old regime only'),
                  _amount(c, 'c80', '80C: PF, life insurance, ELSS', helper: 'Limit 1,50,000, old regime only'),
                  _amount(c, 'd80', '80D: health insurance premium', helper: 'Limit 25,000, old regime only'),
                  _amount(c, 'home', '24(b): home loan interest', helper: 'Limit 2,00,000, old regime only'),
                  _amount(c, 'npsSelf', '80CCD(1B): NPS you add yourself', helper: 'Limit 50,000, old regime only'),
                  _amount(c, 'enps', '80CCD(2): employer NPS', helper: 'Allowed in both regimes; limit 10% (old) or 14% (new) of basic'),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('I live in a metro city'),
                    subtitle: const Text('Delhi, Mumbai, Kolkata, Chennai, Hyderabad, Bengaluru, Pune, Ahmedabad', style: TextStyle(fontSize: 12)),
                    value: _metro,
                    onChanged: (v) => setState(() => _metro = v),
                  ),
                ],
              ),
            ],
          ),
        ),
        CalcButton(
          label: 'Calculate tax for ${_year.assessmentYear}',
          onTap: () => setState(() => _calculated = true),
        ),
        const SizedBox(height: 14),
        if (_calculated && !hasIncome)
          CalcCard(child: Text('Enter your gross salary to see the tax.', style: TextStyle(color: c.muted))),
        if (_calculated && hasIncome) ...[
          _resultCard(c, chosen),
          const SizedBox(height: 4),
          CalcCard(
            title: 'Compare both regimes',
            child: _CompareTable(newR: newR, oldR: oldR),
          ),
          CalcCard(
            title: 'Deductions used',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _deductionList(c, _newRegime ? 'New regime' : 'Old regime', chosen),
                const SizedBox(height: 10),
                _deductionList(c, _newRegime ? 'Old regime' : 'New regime', other),
              ],
            ),
          ),
        ],
        const SizedBox(height: 4),
        Text(
          'An estimate for ${_year.label}, not advice. It leaves out other allowances (LTA, meal and telephone), capital gains at special rates, '
          'senior-citizen slabs and surcharge marginal relief. Check your figures on incometax.gov.in or with a tax adviser before you file.',
          style: TextStyle(color: c.muted, fontSize: 11, height: 1.4),
        ),
      ],
    );
  }

  Widget _header(MonovaColors c) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(gradient: c.hero, borderRadius: BorderRadius.circular(22)),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: c.onAccent.withValues(alpha: 0.18),
              child: Icon(Icons.receipt_long_rounded, color: c.onAccent, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Income tax calculator', style: TextStyle(color: c.onAccent, fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text('Know your tax easily', style: TextStyle(color: c.onAccent.withValues(alpha: 0.9))),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _regimeTile(MonovaColors c, {required String title, required String subtitle, required bool selected, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? c.accentStart.withValues(alpha: 0.12) : c.base,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? c.accentStart : c.border, width: selected ? 2 : 1),
        ),
        child: Column(
          children: [
            Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: selected ? c.accentStart : c.muted),
            const SizedBox(height: 6),
            Text(title, style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
            Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  /// A main amount: an icon, a label, and a rupee field.
  Widget _iconRow(MonovaColors c, IconData icon, String label, String key, {bool optional = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: c.base, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
          child: Row(
            children: [
              Icon(icon, color: c.accentStart),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _ctl(key),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: optional ? '$label (optional)' : label,
                    border: InputBorder.none,
                    isDense: true,
                  ),
                ),
              ),
              Text('₹', style: TextStyle(color: c.muted, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );

  Widget _amount(MonovaColors c, String key, String label, {String? helper}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: _ctl(key),
          onChanged: (_) => setState(() {}),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label, prefixText: '₹ ', helperText: helper, helperMaxLines: 2, isDense: true),
        ),
      );

  /// The estimate for the chosen regime: the total large, then the breakdown underneath.
  Widget _resultCard(MonovaColors c, RegimeResult r) {
    final b = r.breakdown;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.income.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.income.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(radius: 20, backgroundColor: c.income.withValues(alpha: 0.2), child: Icon(Icons.check_rounded, color: c.income)),
              const SizedBox(width: 12),
              Expanded(child: Text('Your estimated tax', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700, fontSize: 15))),
              Text(r.isNew ? 'New regime' : 'Old regime', style: TextStyle(color: c.accentStart, fontWeight: FontWeight.w700, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(money(r.total.toDouble()), style: TextStyle(color: c.ink, fontSize: 34, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 2),
          Text('per year, about ${money(r.total / 12)} a month, ${_year.assessmentYear}', style: TextStyle(color: c.muted, fontSize: 13)),
          const SizedBox(height: 14),
          Text('Tax breakdown', style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          _line(c, 'Taxable income', money(b.taxableIncome.toDouble())),
          _line(c, 'Tax on slabs', money(b.slabTax.toDouble())),
          _line(c, 'Rebate (section 156)', '- ${money(b.rebate.toDouble())}'),
          _line(c, 'Surcharge', money(b.surcharge.toDouble())),
          _line(c, 'Cess (4%)', money(b.cess.toDouble())),
          const Divider(height: 14),
          _line(c, 'Total tax', money(r.total.toDouble()), strong: true),
        ],
      ),
    );
  }

  Widget _line(MonovaColors c, String label, String value, {bool strong = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(child: Text(label, style: TextStyle(color: c.muted, fontSize: 12, fontWeight: strong ? FontWeight.w800 : FontWeight.w500))),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: TextStyle(color: c.ink, fontSize: 12, fontWeight: strong ? FontWeight.w800 : FontWeight.w600)),
            ),
          ],
        ),
      );

  Widget _deductionList(MonovaColors c, String title, RegimeResult r) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: c.muted, fontWeight: FontWeight.w700, fontSize: 12)),
          const SizedBox(height: 4),
          if (r.deductions.isEmpty)
            Text('None', style: TextStyle(color: c.ink, fontSize: 13))
          else
            for (final item in r.deductions)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(child: Text(item.label, style: TextStyle(color: c.ink, fontSize: 13))),
                    Text(money(item.amount.toDouble()), style: TextStyle(color: c.ink, fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
        ],
      );
}

/// The two regimes side by side, one line per item. Figures shrink rather than wrap on a narrow phone.
class _CompareTable extends StatelessWidget {
  const _CompareTable({required this.newR, required this.oldR});

  final RegimeResult newR;
  final RegimeResult oldR;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    Widget row(String label, String n, String o, {bool strong = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(flex: 4, child: Text(label, style: TextStyle(color: c.ink, fontSize: 13, fontWeight: strong ? FontWeight.w800 : FontWeight.w500))),
              Expanded(flex: 3, child: _Figure(text: n, bold: strong)),
              Expanded(flex: 3, child: _Figure(text: o, bold: strong)),
            ],
          ),
        );
    String m(int v) => money(v.toDouble());
    final header = TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w700);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(flex: 4, child: Text('', style: header)),
          Expanded(flex: 3, child: Text('New', textAlign: TextAlign.right, style: header)),
          Expanded(flex: 3, child: Text('Old', textAlign: TextAlign.right, style: header)),
        ]),
        const Divider(height: 12),
        row('Income before deductions', m(newR.income), m(oldR.income)),
        row('Deductions', m(newR.income - newR.taxable), m(oldR.income - oldR.taxable)),
        row('Taxable income', m(newR.taxable), m(oldR.taxable)),
        row('Tax on slabs', m(newR.breakdown.slabTax), m(oldR.breakdown.slabTax)),
        row('Rebate (section 156)', m(-newR.breakdown.rebate), m(-oldR.breakdown.rebate)),
        row('Surcharge', m(newR.breakdown.surcharge), m(oldR.breakdown.surcharge)),
        row('Cess (4%)', m(newR.breakdown.cess), m(oldR.breakdown.cess)),
        const Divider(height: 12),
        row('Total tax a year', m(newR.total), m(oldR.total), strong: true),
        row('Per month, estimate', m(newR.total ~/ 12), m(oldR.total ~/ 12), strong: true),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.text, required this.bold});

  final String text;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Text(text, style: TextStyle(color: c.ink, fontSize: 13, fontWeight: bold ? FontWeight.w800 : FontWeight.w500)),
    );
  }
}
