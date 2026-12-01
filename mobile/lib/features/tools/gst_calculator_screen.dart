import 'package:flutter/material.dart';

import '../../core/calc_ui.dart';
import '../../core/format.dart';
import '../../core/theme.dart';

/// GST calculator: add GST to a price, or take it out of a price that already includes it. Shows the CGST and SGST split.
class GstCalculatorScreen extends StatefulWidget {
  const GstCalculatorScreen({super.key});

  @override
  State<GstCalculatorScreen> createState() => _GstCalculatorScreenState();
}

class _GstCalculatorScreenState extends State<GstCalculatorScreen> {
  final _amount = TextEditingController(text: '10000');
  double _rate = 18;
  bool _addGst = true;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final value = double.tryParse(_amount.text.replaceAll(',', '')) ?? 0;
    final gst = _addGst ? value * _rate / 100 : value - value / (1 + _rate / 100);
    final base = _addGst ? value : value - gst;
    final total = _addGst ? value + gst : value;

    return CalcPage(
      title: 'GST calculator',
      children: [
        Center(
          child: CalcSwitch<bool>(
            value: _addGst,
            options: const [(true, 'Add GST'), (false, 'Remove GST')],
            onChanged: (v) => setState(() => _addGst = v),
          ),
        ),
        const SizedBox(height: 14),
        CalcHeroTile(label: _addGst ? 'Total with GST' : 'Price before GST', value: money(_addGst ? total : base)),
        const SizedBox(height: 12),
        CalcCard(
          title: 'Price',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CalcBigInput(controller: _amount, label: _addGst ? 'Price before GST' : 'Price including GST', onChanged: () => setState(() {})),
              const SizedBox(height: 14),
              Text('GST rate', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final r in [5, 12, 18, 28])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: GestureDetector(
                          onTap: () => setState(() => _rate = r.toDouble()),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _rate == r ? c.accentStart : c.base,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: _rate == r ? c.accentStart : c.border),
                            ),
                            child: Text('$r%', style: TextStyle(color: _rate == r ? c.onAccent : c.ink, fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        CalcStatGrid(items: [
          ('Base amount', money(base)),
          ('GST (${_rate.toStringAsFixed(0)}%)', money(gst)),
          ('CGST (${(_rate / 2).toStringAsFixed(1)}%)', money(gst / 2)),
          ('SGST (${(_rate / 2).toStringAsFixed(1)}%)', money(gst / 2)),
        ]),
        const SizedBox(height: 12),
        CalcCard(
          child: Row(
            children: [
              Expanded(child: Text('Total', style: TextStyle(fontWeight: FontWeight.w800, color: c.ink))),
              Text(money(total), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: c.ink)),
            ],
          ),
        ),
        Text(
          'CGST and SGST split applies to a sale within one state. A sale to another state pays IGST at the full rate.',
          style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }
}
