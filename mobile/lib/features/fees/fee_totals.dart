import 'package:material_ui/material_ui.dart';

import '../../core/fees/fee_plan.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';

class FeeTotalsView extends StatelessWidget {
  const FeeTotalsView(this.totals, {super.key});
  final FeeTotals totals;
  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    Widget line(String key, int value, {bool strong = false, Color? color}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            children: [
              Text(tr(key)),
              Text(
                money(value / 100),
                style: TextStyle(
                  color: color,
                  fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line('trade_totalFees', totals.due),
        line('fee_paid', totals.paid, color: c.income),
        line('trade_feeBalance', totals.remaining, strong: true),
        if (totals.overdue > 0)
          line('fee_overdue', totals.overdue, color: c.expense),
        if (totals.advance > 0) line('trade_advance', totals.advance),
      ],
    );
  }
}
