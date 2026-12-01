import 'package:flutter/material.dart';

import '../../core/calc_ui.dart';
import '../../core/format.dart';
import '../../core/income_tax.dart';
import '../../core/theme.dart';

/// Income tax for a salaried person: new and old regime side by side, with HRA, deductions, rebate, surcharge and cess.
/// The tax rules are in core/income_tax.dart. This screen only collects the figures and shows the result.
class IncomeTaxScreen extends StatefulWidget {
  const IncomeTaxScreen({super.key});

  @override
  State<IncomeTaxScreen> createState() => _IncomeTaxScreenState();
}

class _IncomeTaxScreenState extends State<IncomeTaxScreen> {
  final Map<String, TextEditingController> _fields = {};
  bool _metro = false;
  bool _compare = false;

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
      );

  Widget _amount(MonovaColors c, String key, String label, {String? helper}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: _ctl(key),
        onChanged: (_) => setState(() {}),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label, prefixText: '₹ ', helperText: helper, helperMaxLines: 2, isDense: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final inputs = _inputs;
    final newR = newRegimeResult(inputs);
    final oldR = oldRegimeResult(inputs);
    final newWins = newR.total <= oldR.total;
    final best = newWins ? newR : oldR;
    final saving = newWins ? oldR.total - newR.total : newR.total - oldR.total;
    final hasIncome = inputs.salary + inputs.otherIncome > 0;

    return CalcPage(
      title: 'Income tax',
      children: [
        Text('Estimate for an individual in India, $taxRulesYear. Nothing leaves this phone.', style: TextStyle(color: c.muted, fontSize: 12, height: 1.4)),
        const SizedBox(height: 12),
        if (hasIncome) ...[
          CalcHeroTile(label: newWins ? 'Lower tax: New regime' : 'Lower tax: Old regime', value: money(best.total.toDouble())),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(
              'About ${money(best.total / 12)} a month. ${saving == 0 ? 'Both regimes give the same tax.' : 'Saves ${money(saving.toDouble())} a year against the other regime.'}',
              style: TextStyle(color: c.ink, height: 1.4),
            ),
          ),
        ] else
          CalcCard(child: Text('Enter your gross salary to see the tax under each regime.', style: TextStyle(color: c.muted, height: 1.4))),
        CalcCard(
          title: 'Your salary',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _amount(c, 'salary', 'Gross salary per year', helper: 'Total before any deduction, as on Form 16 Part A'),
              _amount(c, 'basic', 'Basic salary per year', helper: 'Used for the HRA and NPS limits'),
              _amount(c, 'other', 'Other income per year (optional)', helper: 'Rent received, freelance, business profit, interest'),
              _amount(c, 'savings', 'Savings account interest (optional)', helper: 'Deductible up to 10,000 in the old regime (80TTA)'),
            ],
          ),
        ),
        CalcCard(
          title: 'HRA and rent',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _amount(c, 'hra', 'HRA received per year', helper: 'From your salary slip or payroll'),
              _amount(c, 'rent', 'Rent paid per year', helper: 'Total rent you paid in the year'),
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
        ),
        CalcCard(
          title: 'Deductions',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Old regime only, except employer NPS, which both regimes allow.', style: TextStyle(color: c.muted, fontSize: 12)),
              const SizedBox(height: 10),
              _amount(c, 'pt', 'Professional tax paid per year', helper: 'Up to 2,500'),
              _amount(c, 'c80', '80C: PF, life insurance, ELSS, tuition fees', helper: 'Limit 1,50,000'),
              _amount(c, 'd80', '80D: health insurance premium', helper: 'Limit 25,000'),
              _amount(c, 'home', '24(b): home loan interest, own home', helper: 'Limit 2,00,000'),
              _amount(c, 'npsSelf', '80CCD(1B): NPS you add yourself', helper: 'Limit 50,000'),
              _amount(c, 'enps', '80CCD(2): employer NPS contribution', helper: 'Limit 10% of basic (old), 14% of basic (new)'),
            ],
          ),
        ),
        if (hasIncome) ...[
          Center(
            child: CalcSwitch<bool>(
              value: _compare,
              options: const [(false, 'Summary'), (true, 'Full comparison')],
              onChanged: (v) => setState(() => _compare = v),
            ),
          ),
          const SizedBox(height: 12),
          if (!_compare)
            CalcStatGrid(items: [
              ('New regime tax', money(newR.total.toDouble())),
              ('Old regime tax', money(oldR.total.toDouble())),
              ('New: effective rate', _rate(newR)),
              ('Old: effective rate', _rate(oldR)),
            ])
          else ...[
            _CompareTable(newR: newR, oldR: oldR),
            const SizedBox(height: 12),
            CalcCard(
              title: 'Deductions used',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _deductionList(c, 'New regime', newR),
                  const SizedBox(height: 10),
                  _deductionList(c, 'Old regime', oldR),
                ],
              ),
            ),
          ],
        ],
        const SizedBox(height: 4),
        Text(
          'An estimate, not advice. It leaves out other allowances (LTA, meal and telephone), capital gains at special rates, '
          'senior-citizen slabs and surcharge marginal relief. Check your figures on incometax.gov.in or with a tax adviser before you file.',
          style: TextStyle(color: c.muted, fontSize: 11, height: 1.4),
        ),
      ],
    );
  }

  String _rate(RegimeResult r) => r.income == 0 ? '0%' : '${(r.total * 100 / r.income).toStringAsFixed(1)}%';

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
    return CalcCard(
      title: 'Compare the two regimes',
      child: Column(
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
          row('Rebate or relief', m(-newR.breakdown.rebate), m(-oldR.breakdown.rebate)),
          row('Surcharge', m(newR.breakdown.surcharge), m(oldR.breakdown.surcharge)),
          row('Cess (4%)', m(newR.breakdown.cess), m(oldR.breakdown.cess)),
          const Divider(height: 12),
          row('Total tax a year', m(newR.total), m(oldR.total), strong: true),
          row('Per month, estimate', m(newR.total ~/ 12), m(oldR.total ~/ 12), strong: true),
        ],
      ),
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
