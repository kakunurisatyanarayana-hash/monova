import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/calc_ui.dart';
import '../../core/theme.dart';
import '../../core/unit_calc.dart';

/// Unit converter. Pick a category, type a value, and every unit in that category shows the converted value at once.
/// Tap a unit to make it the one you typed in. Works offline.
class UnitConverterScreen extends StatefulWidget {
  const UnitConverterScreen({super.key});

  @override
  State<UnitConverterScreen> createState() => _UnitConverterScreenState();
}

class _UnitConverterScreenState extends State<UnitConverterScreen> {
  final _value = TextEditingController(text: '1');
  int _category = 0;
  String _fromSymbol = 'acre';

  static final _digits = NumberFormat('#,##,##0.######', 'en_IN');

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  UnitCategory get _cat => unitCategories[_category];

  void _pickCategory(int i) {
    setState(() {
      _category = i;
      _fromSymbol = unitCategories[i].units.first.symbol;
    });
  }

  /// Plain digits for everyday sizes; scientific form only for very large or very small numbers.
  static String _fmt(double v) {
    if (v.isNaN || v.isInfinite) return '—';
    if (v == 0) return '0';
    final a = v.abs();
    if (a >= 1e12 || a < 1e-6) return v.toStringAsExponential(4);
    return _digits.format(v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final cat = _cat;
    final from = cat.unit(_fromSymbol);
    final typed = double.tryParse(_value.text.trim().replaceAll(',', '')) ?? 0;
    final base = from.toBase(typed);

    return CalcPage(
      title: 'Unit converter',
      children: [
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: unitCategories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ChoiceChip(
              label: Text(unitCategories[i].name),
              selected: i == _category,
              onSelected: (_) => _pickCategory(i),
            ),
          ),
        ),
        const SizedBox(height: 12),
        CalcBigInput(controller: _value, label: 'Value in ${from.name.toLowerCase()}', prefix: '', onChanged: () => setState(() {})),
        const SizedBox(height: 8),
        Text(cat.note, style: TextStyle(color: c.muted, fontSize: 12)),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
          child: Column(
            children: [
              for (var i = 0; i < cat.units.length; i++) ...[
                _UnitRow(
                  unit: cat.units[i],
                  value: _fmt(cat.units[i].fromBase(base)),
                  selected: cat.units[i].symbol == from.symbol,
                  onTap: () => setState(() => _fromSymbol = cat.units[i].symbol),
                ),
                if (i < cat.units.length - 1) Divider(height: 1, color: c.border),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Tap a unit to use it as the one you typed. Land: 1 acre = 100 cents = 40 gunta (Indian sizes use 1 gunta = 1,089 sq ft).',
          style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }
}

class _UnitRow extends StatelessWidget {
  const _UnitRow({required this.unit, required this.value, required this.selected, required this.onTap});

  final UnitDef unit;
  final String value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return InkWell(
      onTap: onTap,
      child: Container(
        color: selected ? c.accentStart.withValues(alpha: 0.10) : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(unit.name, style: TextStyle(color: c.ink, fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
                  Text(unit.symbol, style: TextStyle(color: c.muted, fontSize: 12)),
                ],
              ),
            ),
            Text(
              value,
              style: TextStyle(color: selected ? c.accentStart : c.ink, fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}
