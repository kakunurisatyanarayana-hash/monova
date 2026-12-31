import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../core/calc_ui.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/unit_calc.dart';

/// Unit converter. Type an amount, choose the unit it is in (From) and the unit to show it in (To).
/// The result is shown big, and the same amount is listed in every other unit of the category. Works offline.
class UnitConverterScreen extends StatefulWidget {
  const UnitConverterScreen({super.key});

  @override
  State<UnitConverterScreen> createState() => _UnitConverterScreenState();
}

class _UnitConverterScreenState extends State<UnitConverterScreen> {
  final _amount = TextEditingController(text: '1');
  int _category = 1; // Area and land: 1 acre to cents is the usual first question
  String _from = 'acre';
  String _to = 'cent';

  static final _digits = NumberFormat('#,##,##0.######', 'en_IN');

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  UnitCategory get _cat => unitCategories[_category];

  void _pickCategory(int i) {
    final units = unitCategories[i].units;
    setState(() {
      _category = i;
      if (i == 1) {
        _from = 'acre';
        _to = 'cent';
      } else {
        _from = units.first.symbol;
        _to = units.length > 1 ? units[1].symbol : units.first.symbol;
      }
    });
  }

  void _swap() => setState(() {
        final t = _from;
        _from = _to;
        _to = t;
      });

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
    final from = cat.unit(_from);
    final to = cat.unit(_to);
    final typed = double.tryParse(_amount.text.trim().replaceAll(',', '')) ?? 0;
    final result = convertUnit(typed, from, to);
    final base = from.toBase(typed);

    return CalcPage(
      title: tr('fin_unit_title'),
      maxWidth: 560,
      children: [
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: unitCategories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ChoiceChip(
              label: Text(unitCategories[i].name),
              selected: i == _category,
              onSelected: (_) => _pickCategory(i),
            ),
          ),
        ),
        const SizedBox(height: 14),
        CalcCard(
          title: tr('fin_unit_from'),
          child: Column(
            children: [
              CalcBigInput(controller: _amount, label: tr('fin_amount'), prefix: '', onChanged: () => setState(() {})),
              const SizedBox(height: 10),
              _UnitPick(cat: cat, value: _from, onChanged: (s) => setState(() => _from = s)),
            ],
          ),
        ),
        Center(
          child: IconButton.filledTonal(
            tooltip: tr('fin_unit_swap'),
            onPressed: _swap,
            icon: Icon(Icons.swap_vert_rounded, color: c.accentStart),
          ),
        ),
        CalcCard(
          title: tr('fin_unit_to'),
          child: Column(
            children: [
              CalcHeroTile(label: trf('fin_unit_result_in', {'unit': to.name.toLowerCase()}), value: '${_fmt(result)} ${to.symbol}'),
              const SizedBox(height: 4),
              Text(
                '${_fmt(typed)} ${from.symbol} = ${_fmt(result)} ${to.symbol}',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted, fontSize: 13),
              ),
              const SizedBox(height: 10),
              _UnitPick(cat: cat, value: _to, onChanged: (s) => setState(() => _to = s)),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(tr('fin_unit_every'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: c.ink)),
        const SizedBox(height: 10),
        CalcStatGrid(items: [
          for (final u in cat.units) (u.name, '${_fmt(u.fromBase(base))} ${u.symbol}'),
        ]),
        const SizedBox(height: 4),
        Text(
          trf('fin_unit_note', {'note': cat.note}),
          style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }
}

/// A unit chooser: a box showing the current unit, opening the list of units of the category.
class _UnitPick extends StatelessWidget {
  const _UnitPick({required this.cat, required this.value, required this.onChanged});

  final UnitCategory cat;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          itemHeight: null,
          isExpanded: true,
          icon: Icon(Icons.expand_more_rounded, color: c.accentStart),
          style: TextStyle(color: c.ink, fontSize: 16, fontWeight: FontWeight.w700),
          dropdownColor: c.raised,
          items: [
            for (final u in cat.units)
              DropdownMenuItem(
                value: u.symbol,
                child: Text('${u.name} (${u.symbol})'),
              ),
          ],
          onChanged: (s) {
            if (s != null) onChanged(s);
          },
        ),
      ),
    );
  }
}
