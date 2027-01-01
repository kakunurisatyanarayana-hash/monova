import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/dining.dart';

import 'package:monova_app/core/voice/local_commands.dart';
import 'package:monova_app/services/app_action_registry.dart';

void main() {
  test('explicit decimal GST is retained through voice validation', () {
    final args = localGst('calculate GST 2.5% on 1000 inclusive')!;
    expect(args['gstRate'], 2.5);
    expect(AppActionRegistry.validateAction('calculate_gst', args), isNull);
    expect(localGst('calculate GST 101% on 1000'), isNull);
    expect(
      AppActionRegistry.validateAction('calculate_gst', {
        ...args,
        'gstRate': 2.555,
      }),
      isNotNull,
    );
  });

  test('Old receipts default to adding CGST and SGST', () {
    final legacy = BillCharges.read({'ac': 0, 'gst': 1800, 'tip': 0});
    expect(legacy.json(), {'ac': 0, 'gst': 1800, 'tip': 0});
    final a = legacy.on(10000);
    expect([a.taxable, a.cgst, a.sgst, a.billed], [10000, 900, 900, 11800]);
  });
  test(
    'Inclusive GST never increases displayed price, with AC and tip separate',
    () {
      final a = const BillCharges(
        gst: 500,
        inclusive: true,
        ac: 1000,
        tip: 500,
      ).on(10500);
      expect(
        [a.gross, a.taxable, a.cgst, a.sgst, a.billed, a.received],
        [11550, 11000, 275, 275, 11550, 12075],
      );
    },
  );
  test('Bill tax type survives reopen and daily collection sums', () {
    final date = DateTime(2027, 1, 1);
    final tickets = <Ticket>[];
    for (final type in GstSplit.values) {
      final t = Ticket(
        id: type.name,
        table: '1',
        guests: 1,
        lines: const [OrderLine('Meal', 11800, 1)],
        charges: BillCharges(gst: 1800, split: type, inclusive: true),
      );
      final saved = Ticket.read(t.checkout(Tender.upi, date).json());
      final a = saved.amounts;
      expect(a.billed, 11800);
      expect(a.taxable, 10000);
      expect(a.igst, type == GstSplit.integrated ? 1800 : 0);
      expect(a.cgst, type == GstSplit.integrated ? 0 : 900);
      expect(a.sgst, type == GstSplit.state ? 900 : 0);
      expect(a.utgst, type == GstSplit.territory ? 900 : 0);
      tickets.add(saved);
    }
    expect(DiningDay(tickets, date).collected, 35400);
  });
  test('Rounding reconciles every paise for inclusive and additive taxes', () {
    for (final type in GstSplit.values) {
      for (final rate in [0, 25, 300, 500, 1250, 1800, 2800, 4000, 10000]) {
        for (final price in [1, 2, 3, 5, 99, 101, 99999, 10000001]) {
          for (final inclusive in [true, false]) {
            final a = BillCharges(
              gst: rate,
              split: type,
              inclusive: inclusive,
            ).on(price);
            expect(a.taxable + a.tax, a.billed);
            expect(a.taxable, greaterThanOrEqualTo(0));
            expect(a.billed, inclusive ? price : price + a.tax);
          }
        }
      }
    }
  });
}
