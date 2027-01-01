import 'package:material_ui/material_ui.dart';

import '../../core/calc_ui.dart';
import '../../core/business/dining.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';

/// GST calculator: add GST to a price, or take it out of a price that already includes it. Shows the CGST and SGST split.
class GstCalculatorScreen extends StatefulWidget {
  const GstCalculatorScreen({super.key, this.initialParams});
  final Map<String, dynamic>? initialParams;

  @override
  State<GstCalculatorScreen> createState() => _GstCalculatorScreenState();
}

class _GstCalculatorScreenState extends State<GstCalculatorScreen> {
  final _amount = TextEditingController(text: '10000');
  final _custom = TextEditingController(text: '18');
  GstSplit _split = GstSplit.state;
  void setRate(num value) {
    _custom.text = value.toString().replaceFirst(RegExp(r'\.0$'), '');
  }

  bool _addGst = true;

  @override
  void didUpdateWidget(covariant GstCalculatorScreen oldWidget) {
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
    if (p['amount'] is num) _amount.text = '${p['amount']}';
    if (p['gstRate'] is num) setRate(p['gstRate'] as num);
    if (p['mode'] is String) _addGst = p['mode'] == 'exclusive';
  }

  @override
  void dispose() {
    _amount.dispose();
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final value =
        double.tryParse(_amount.text.replaceAll(',', '')) ?? double.nan;
    final raw = _custom.text.trim();
    final rate = double.tryParse(raw);
    final valid =
        rate != null &&
        rate <= 100 &&
        RegExp(r'^(?:[0-9]+(?:\.[0-9]{0,2})?|\.[0-9]{1,2})$').hasMatch(raw);
    final usable =
        valid && value.isFinite && value >= 0 && value <= 45035996273704;
    final charges = BillCharges(
      gst: valid ? (rate * 100).round() : 0,
      inclusive: !_addGst,
      split: _split,
    );
    final a = charges.on(usable ? (value * 100).round() : 0);
    final total = a.billed / 100, base = a.taxable / 100;
    final half = (charges.gst / 200).toString();
    return CalcPage(
      title: tr('fin_gst_title'),
      children: [
        Center(
          child: CalcSwitch<bool>(
            value: _addGst,
            options: [(true, tr('fin_gst_add')), (false, tr('fin_gst_remove'))],
            onChanged: (v) => setState(() => _addGst = v),
          ),
        ),
        const SizedBox(height: 14),
        CalcHeroTile(
          label: _addGst
              ? tr('fin_gst_total_with')
              : tr('fin_gst_price_before'),
          value: usable ? money(_addGst ? total : base) : '—',
        ),
        const SizedBox(height: 12),
        CalcCard(
          title: tr('fin_gst_price'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CalcBigInput(
                controller: _amount,
                label: _addGst
                    ? tr('fin_gst_price_before')
                    : tr('fin_gst_price_incl'),
                onChanged: () => setState(() {}),
              ),
              const SizedBox(height: 14),
              Text(
                tr('fin_gst_rate'),
                style: TextStyle(
                  color: c.muted,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final r in [0, 5, 12, 18, 28])
                    ChoiceChip(
                      label: Text('$r%'),
                      selected: valid && rate == r,
                      onSelected: (_) => setState(() => setRate(r)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _custom,
                onChanged: (_) => setState(() {}),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'GST',
                  suffixText: '%',
                  errorText: valid ? null : '0 - 100% · 0.01',
                ),
              ),
              if (valid && !usable) Text(tr('trade_check')),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final kind in GstSplit.values)
                    ChoiceChip(
                      label: Text(kind.label),
                      selected: _split == kind,
                      onSelected: (_) => setState(() => _split = kind),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (usable) ...[
          CalcStatGrid(
            items: [
              (tr('fin_gst_base'), money(base)),
              (trf('fin_gst_gst_pct', {'rate': raw}), money(a.tax / 100)),
              if (_split != GstSplit.integrated) ...[
                (trf('fin_gst_cgst_pct', {'rate': half}), money(a.cgst / 100)),
                if (_split == GstSplit.state)
                  (trf('fin_gst_sgst_pct', {'rate': half}), money(a.sgst / 100))
                else
                  ('UTGST $half%', money(a.utgst / 100)),
              ] else
                ('IGST $raw%', money(a.igst / 100)),
            ],
          ),
          const SizedBox(height: 12),
          CalcCard(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(
                  tr('fin_gst_total'),
                  style: TextStyle(fontWeight: FontWeight.w800, color: c.ink),
                ),
                Text(
                  money(total),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: c.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
        Text(
          tr('fin_gst_note'),
          style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }
}
