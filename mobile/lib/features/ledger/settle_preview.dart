import 'package:material_ui/material_ui.dart';

import '../../core/credit_ledger.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/i18n.dart';

/// Shows exactly what "Settle" will do before anything is saved: each bill that is included, how many days it
/// has been open, its interest, the bills left out because they are dated later, and the total to collect.
/// Pops with 'settle', 'change' (pick another date) or nothing (cancel).
class SettlePreview extends StatelessWidget {
  const SettlePreview({
    super.key,
    required this.settleOn,
    required this.rate,
    required this.breakdowns,
    required this.excluded,
    required this.totalCents,
  });

  final DateTime settleOn;
  final double rate;
  final List<BillBreakdown> breakdowns;
  final List<CreditBill> excluded;
  final int totalCents;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final day = dayLabel(settleOn);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(trf('ledger_settle_on', {'day': day}), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.ink)),
            const SizedBox(height: 6),
            Text(
              trf(rate > 0 ? 'ledger_settle_rule' : 'ledger_settle_rule_no_interest', {'day': day, 'rate': rate.toStringAsFixed(rate % 1 == 0 ? 0 : 2)}),
              style: TextStyle(color: c.muted, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 14),
            if (breakdowns.isEmpty)
              Text(trf('ledger_settle_none', {'day': day}), style: TextStyle(color: c.expense, fontWeight: FontWeight.w600)),
            for (final b in breakdowns) _billCard(context, b),
            if (excluded.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(trf('ledger_settle_excluded', {'day': day}), style: TextStyle(fontWeight: FontWeight.w800, color: c.ink)),
              const SizedBox(height: 6),
              for (final bill in excluded)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    trf('ledger_settle_stays_open', {'date': dayLabel(bill.date), 'name': _name(bill), 'amount': money(bill.finalCents / 100)}),
                    style: TextStyle(color: c.muted, fontSize: 13),
                  ),
                ),
            ],
            const Divider(height: 24),
            Row(
              children: [
                Expanded(child: Text(tr('ledger_settle_total'), style: TextStyle(fontWeight: FontWeight.w800, color: c.ink))),
                Text(money(totalCents / 100), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: c.accentStart)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              tr(rate > 0 ? 'ledger_settle_total_note' : 'ledger_settle_total_no_interest'),
              style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, 'change'),
                    child: Text(tr('ledger_settle_change_date')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: totalCents <= 0 ? null : () => Navigator.pop(context, 'settle'),
                    child: Text(trf('ledger_settle_amount', {'amount': money(totalCents / 100)})),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _billCard(BuildContext context, BillBreakdown b) {
    final c = context.monova;
    final perYear = rate.toStringAsFixed(rate % 1 == 0 ? 0 : 2);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.raised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${dayLabel(b.bill.date)} · ${_name(b.bill)}', style: TextStyle(fontWeight: FontWeight.w800, color: c.ink)),
          const SizedBox(height: 6),
          _row(tr('ledger_bill_amount'), money(b.bill.finalCents / 100), c),
          _row(tr('ledger_bill_paid'), money(b.paidCents / 100), c),
          _row(tr('ledger_bill_unpaid'), money(b.openCents / 100), c),
          if (rate > 0) _row(tr('ledger_bill_open_for'), trf(b.daysOpen == 1 ? 'ledger_bill_days_one' : 'ledger_bill_days_many', {'days': b.daysOpen, 'rate': perYear}), c),
          if (rate > 0) _row(tr('ledger_bill_interest'), money(b.interestCents / 100), c, strong: true),
        ],
      ),
    );
  }

  Widget _row(String label, String value, MonovaColors c, {bool strong = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: TextStyle(color: c.muted, fontSize: 13))),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: strong ? FontWeight.w800 : FontWeight.w600, color: c.ink)),
        ],
      ),
    );
  }

  String _name(CreditBill bill) => bill.billerName.isEmpty ? bill.description : bill.billerName;
}
