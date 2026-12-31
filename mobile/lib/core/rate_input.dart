import 'package:monova_app/core/input_rules.dart';
import 'package:material_ui/material_ui.dart';

import 'rate_units.dart';
import 'theme.dart';
import 'i18n.dart';

String _unitLabel(RateUnit unit) => switch (unit) {
  RateUnit.percentYear => "${tr('fin_lc_yearly')} (%)",
  RateUnit.percentMonth => "${tr('fin_lc_monthly')} (%)",
  RateUnit.rupeesPer100Month => "${tr('fin_lc_monthly')} (₹ / ₹100)",
  RateUnit.rupeesPer1000Month => "${tr('fin_lc_monthly')} (₹ / ₹1,000)",
};

String _cost(double annual) {
  if (currentLang == AppLang.en) return plainRateExplanation(annual);
  final monthly = annual / 12;
  return "${tr('fin_lc_yearly')} · ${plainRate(annual)}%\n"
      "${tr('fin_lc_monthly')} · ₹100 → ₹${monthly.toStringAsFixed(2)} · "
      "₹1,000 → ₹${(monthly * 10).toStringAsFixed(2)} · "
      "₹10,000 → ₹${(monthly * 100).toStringAsFixed(2)}";
}

/// A rate field with a scroll picker, the unit choice, and a plain sentence that says what the rate costs.
/// The person can scroll to a value, or type one exactly.
class RateInput extends StatelessWidget {
  const RateInput({
    super.key,
    required this.controller,
    required this.unit,
    required this.onUnitChanged,
    this.onChanged,
  });

  final TextEditingController controller;
  final RateUnit unit;
  final ValueChanged<RateUnit> onUnitChanged;
  final VoidCallback? onChanged;

  Future<void> _pick(BuildContext context) async {
    final current = double.tryParse(controller.text.trim()) ?? 0;
    final picked = await showModalBottomSheet<double>(
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      context: context,
      showDragHandle: true,
      builder: (_) => _RateWheel(unit: unit, initial: current),
    );
    if (!context.mounted || picked == null) return;
    controller.text = plainRate(picked);
    onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final typed = double.tryParse(controller.text.trim());
    final annual = typed == null ? null : toAnnualPercent(typed, unit);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: amountFormatters,
                decoration: InputDecoration(
                  label: MonovaFieldLabel(_unitLabel(unit)),
                ),
                onChanged: (_) => onChanged?.call(),
              ),
            ),
            const SizedBox(width: 10),
            IconButton.outlined(
              tooltip: tr('mcal_choose'),
              onPressed: () => _pick(context),
              icon: const Icon(Icons.tune_rounded),
            ),
          ],
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<RateUnit>(
          key: ValueKey('unit-$unit'),
          initialValue: unit,
          isExpanded: true,
          isDense: false,
          itemHeight: null,
          decoration: InputDecoration(
            label: MonovaFieldLabel(tr('fin_lc_interest_rate')),
          ),
          items: [
            for (final u in RateUnit.values)
              DropdownMenuItem(value: u, child: Text(_unitLabel(u))),
          ],
          onChanged: (v) {
            if (v != null) onUnitChanged(v);
          },
        ),
        if (annual != null && annual > 0) ...[
          const SizedBox(height: 10),
          Text(
            _cost(annual),
            style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
          ),
        ],
      ],
    );
  }
}

/// A scroll wheel of rates for one unit. Returns the value the person chose.
class _RateWheel extends StatefulWidget {
  const _RateWheel({required this.unit, required this.initial});

  final RateUnit unit;
  final double initial;

  @override
  State<_RateWheel> createState() => _RateWheelState();
}

class _RateWheelState extends State<_RateWheel> {
  // Interest-free entries use the switch, so the picker starts at the first positive step.
  late final RateRange _range = rateRange(widget.unit);
  late int _index = _range.indexOf(widget.initial).clamp(1, _range.count - 1);
  late final FixedExtentScrollController _controller =
      FixedExtentScrollController(initialItem: _index - 1);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final chosen = _range.valueAt(_index);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _unitLabel(widget.unit),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 220,
              child: ListWheelScrollView.useDelegate(
                controller: _controller,
                itemExtent: 44,
                diameterRatio: 1.6,
                perspective: 0.003,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: (i) => setState(() => _index = i + 1),
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: _range.count - 1,
                  builder: (context, i) {
                    final selected = i + 1 == _index;
                    return Center(
                      child: Text(
                        plainRate(_range.valueAt(i + 1)),
                        style: TextStyle(
                          fontSize: selected ? 26 : 18,
                          fontWeight: selected
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: selected ? c.accentStart : c.muted,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${plainRate(chosen)} · ${_unitLabel(widget.unit)}',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(tr('common_cancel')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, chosen),
                    child: Text(tr('farm_apply')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
