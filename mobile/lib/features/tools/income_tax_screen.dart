import 'package:flutter/material.dart';

import '../../core/calc_ui.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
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
      title: tr('fin_tax_title'),
      children: [
        _header(c),
        CalcCard(
          title: tr('fin_tax_year'),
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
          title: tr('fin_tax_choose'),
          child: Row(
            children: [
              Expanded(
                child: _regimeTile(
                  c,
                  title: tr('fin_tax_old'),
                  subtitle: tr('fin_tax_old_sub'),
                  selected: !_newRegime,
                  onTap: () => setState(() => _newRegime = false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _regimeTile(
                  c,
                  title: tr('fin_tax_new'),
                  subtitle: tr('fin_tax_new_sub'),
                  selected: _newRegime,
                  onTap: () => setState(() => _newRegime = true),
                ),
              ),
            ],
          ),
        ),
        CalcCard(
          title: tr('fin_tax_details'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _iconRow(c, Icons.payments_rounded, tr('fin_tax_gross'), 'salary'),
              _iconRow(c, Icons.home_rounded, tr('fin_tax_hra'), 'hra', optional: true),
              _iconRow(c, Icons.house_siding_rounded, tr('fin_tax_rent_paid'), 'rent', optional: true),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                shape: const Border(),
                title: Text(tr('fin_tax_more'), style: TextStyle(color: c.accentStart, fontWeight: FontWeight.w700)),
                childrenPadding: const EdgeInsets.only(bottom: 6),
                children: [
                  _amount(c, 'basic', tr('fin_tax_basic'), helper: tr('fin_tax_basic_h')),
                  _amount(c, 'house', tr('fin_tax_house'), helper: tr('fin_tax_house_h')),
                  _amount(c, 'other', tr('fin_tax_other'), helper: tr('fin_tax_other_h')),
                  _amount(c, 'savings', tr('fin_tax_savings'), helper: tr('fin_tax_savings_h')),
                  _amount(c, 'pt', tr('fin_tax_pt'), helper: tr('fin_tax_pt_h')),
                  _amount(c, 'c80', tr('fin_tax_c80'), helper: tr('fin_tax_c80_h')),
                  _amount(c, 'd80', tr('fin_tax_d80'), helper: tr('fin_tax_d80_h')),
                  _amount(c, 'home', tr('fin_tax_home'), helper: tr('fin_tax_home_h')),
                  _amount(c, 'npsSelf', tr('fin_tax_nps_self'), helper: tr('fin_tax_nps_self_h')),
                  _amount(c, 'enps', tr('fin_tax_enps'), helper: tr('fin_tax_enps_h')),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(tr('fin_tax_metro')),
                    subtitle: Text(tr('fin_tax_metro_cities'), style: const TextStyle(fontSize: 12)),
                    value: _metro,
                    onChanged: (v) => setState(() => _metro = v),
                  ),
                ],
              ),
            ],
          ),
        ),
        CalcButton(
          label: trf('fin_tax_calc_for', {'year': _year.assessmentYear}),
          onTap: () => setState(() => _calculated = true),
        ),
        const SizedBox(height: 14),
        if (_calculated && !hasIncome)
          CalcCard(child: Text(tr('fin_tax_enter_salary'), style: TextStyle(color: c.muted))),
        if (_calculated && hasIncome) ...[
          _resultCard(c, chosen),
          const SizedBox(height: 4),
          CalcCard(
            title: tr('fin_tax_compare'),
            child: _CompareTable(newR: newR, oldR: oldR),
          ),
          CalcCard(
            title: tr('fin_tax_deductions_used'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _deductionList(c, _newRegime ? tr('fin_tax_new') : tr('fin_tax_old'), chosen),
                const SizedBox(height: 10),
                _deductionList(c, _newRegime ? tr('fin_tax_old') : tr('fin_tax_new'), other),
              ],
            ),
          ),
        ],
        const SizedBox(height: 4),
        Text(
          trf('fin_tax_disclaimer', {'year': _year.label}),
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
                  Text(tr('fin_tax_title'), style: TextStyle(color: c.onAccent, fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(tr('fin_tax_tagline'), style: TextStyle(color: c.onAccent.withValues(alpha: 0.9))),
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
                    labelText: optional ? trf('fin_optional_paren', {'label': label}) : label,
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
              Expanded(child: Text(tr('fin_tax_estimated'), style: TextStyle(color: c.ink, fontWeight: FontWeight.w700, fontSize: 15))),
              Text(r.isNew ? tr('fin_tax_new') : tr('fin_tax_old'), style: TextStyle(color: c.accentStart, fontWeight: FontWeight.w700, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(money(r.total.toDouble()), style: TextStyle(color: c.ink, fontSize: 34, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 2),
          Text(trf('fin_tax_per_year', {'monthly': money(r.total / 12), 'year': _year.assessmentYear}), style: TextStyle(color: c.muted, fontSize: 13)),
          const SizedBox(height: 14),
          Text(tr('fin_tax_breakdown'), style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          _line(c, tr('fin_tax_taxable'), money(b.taxableIncome.toDouble())),
          _line(c, tr('fin_tax_slabs'), money(b.slabTax.toDouble())),
          _line(c, tr('fin_tax_rebate'), '- ${money(b.rebate.toDouble())}'),
          _line(c, tr('fin_tax_surcharge'), money(b.surcharge.toDouble())),
          _line(c, tr('fin_tax_cess'), money(b.cess.toDouble())),
          const Divider(height: 14),
          _line(c, tr('fin_tax_total'), money(r.total.toDouble()), strong: true),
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
            Text(tr('fin_tax_none'), style: TextStyle(color: c.ink, fontSize: 13))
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
          Expanded(flex: 3, child: Text(tr('fin_tax_col_new'), textAlign: TextAlign.right, style: header)),
          Expanded(flex: 3, child: Text(tr('fin_tax_col_old'), textAlign: TextAlign.right, style: header)),
        ]),
        const Divider(height: 12),
        row(tr('fin_tax_before'), m(newR.income), m(oldR.income)),
        row(tr('fin_tax_deductions'), m(newR.income - newR.taxable), m(oldR.income - oldR.taxable)),
        row(tr('fin_tax_taxable'), m(newR.taxable), m(oldR.taxable)),
        row(tr('fin_tax_slabs'), m(newR.breakdown.slabTax), m(oldR.breakdown.slabTax)),
        row(tr('fin_tax_rebate'), m(-newR.breakdown.rebate), m(-oldR.breakdown.rebate)),
        row(tr('fin_tax_surcharge'), m(newR.breakdown.surcharge), m(oldR.breakdown.surcharge)),
        row(tr('fin_tax_cess'), m(newR.breakdown.cess), m(oldR.breakdown.cess)),
        const Divider(height: 12),
        row(tr('fin_tax_total_year'), m(newR.total), m(oldR.total), strong: true),
        row(tr('fin_tax_per_month'), m(newR.total ~/ 12), m(oldR.total ~/ 12), strong: true),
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
