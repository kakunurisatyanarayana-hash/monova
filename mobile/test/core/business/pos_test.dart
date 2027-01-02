import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/dining.dart';
import 'package:monova_app/core/business/live_module.dart';
import 'package:monova_app/core/business/operations.dart';
import 'package:monova_app/core/business/staff.dart';
import 'package:monova_app/core/fees/fee_plan.dart';
import 'package:monova_app/core/fees/fee_structure.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('mixed GST rates, unit discount, exempt item and HSN round trip', () {
    const lines = [
      OrderLine('A', 11000, 2, code: '1234', discount: 1000),
      OrderLine('B', 10000, 1, gst: 1800),
      OrderLine('C', 5000, 1, gst: 0),
    ];
    final amount = const BillCharges(gst: 500)
        .forItems(lines.map((e) => OrderLine.read(e.json())).toList());
    expect(amount.taxableSales, 30000);
    expect(amount.billed, 37800);
    expect(amount.cgst, 1400);
    expect(amount.sgst, 1400);
    expect(
      const BillCharges(
        gst: 500,
        split: GstSplit.integrated,
      ).forItems(lines).igst,
      2800,
    );
    expect(const OrderLine('A', 100, 1, discount: 100).valid, isFalse);
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  Ticket bill(String id, String table) => Ticket(
    id: id,
    table: table,
    guests: 2,
    lines: [OrderLine('Meal', 12345, 1)],
    charges: const BillCharges(gst: 500),
    business: 'A & B',
  );
  test('only complete captured receipts match the bill', () {
    const receipt = <String, dynamic>{
      'state': 'captured',
      'amount': 12963,
      'rrn': '123456789012',
      'payment': 'pay_A12',
    };
    expect(capturedForBill(receipt, 12963), isTrue);
    expect(capturedForBill(receipt, 12962), isFalse);
    expect(capturedForBill(null, 12963), isFalse);
    for (final change in [
      {'state': 'review'},
      {'rrn': 123456789012},
      {'payment': 'pay_'},
      {'payment': null},
      {'amount': '12963'},
    ]) {
      expect(capturedForBill({...receipt, ...change}, 12963), isFalse);
    }
  });
  test(
    'a second bill cannot reuse a provider payment with a new RRN',
    () async {
      final paid = bill(
        'sale-1',
        '1',
      ).checkout(Tender.upi, DateTime.now(), reference: '123456789012');
      final row = {...paid.json(), 'providerId': 'pay_A12'};
      await DiningStore.save(Ticket.read(row));
      await expectLater(
        DiningStore.save(
          Ticket.read({...row, 'id': 'sale-2', 'paymentRef': '123456789013'}),
        ),
        throwsStateError,
      );
      expect((await DiningStore.load()).length, 1);
    },
  );
  test(
    'amount and merchant survive QR encoding, duplicate RRN rejected',
    () async {
      final b = bill('sale-1', '1');
      final code = Uri.parse(paymentCode('shop@bank', b.business, b));
      expect(code.queryParameters['pn'], 'A & B');
      expect(code.queryParameters['am'], '129.63');
      expect(validPayee('bad&am=1@bank'), false);
      final paid = b.checkout(
        Tender.upi,
        DateTime.now(),
        reference: '123456789012',
        account: 'shop@bank',
      );
      await DiningStore.save(paid);
      expect((await DiningStore.load()).single.paymentRef, '123456789012');
      await expectLater(
        DiningStore.save(Ticket.read({...paid.json(), 'id': 'sale-2'})),
        throwsStateError,
      );
    },
  );
  test(
    'two cashiers can add different orders but cannot take the same table',
    () async {
      final base = await ModuleVersion.seed(Desk.tables, includeDevice: false);
      Future<ModuleVersion> sale(String id, String table) async {
        final rows = base.unpack();
        rows[diningKey]!.add(bill(id, table).json());
        return ModuleVersion.prepare(Desk.tables, 1, rows);
      }

      final first = await sale('a', '1'), second = await sale('b', '2');
      final merged = await base.mergeSale(first, second);
      expect(merged.unpack()[diningKey], hasLength(2));
      await expectLater(
        base.mergeSale(first, await sale('c', '1')),
        throwsStateError,
      );
    },
  );
  test(
    'pay correction retains original and leaves calculated net unchanged',
    () {
      final date = DateTime(2027, 1);
      final row = PayMonth({
        'base': 30000,
        'rate': 1000,
      }, date).change({}, settle: true);
      final paid = PayMonth(row, date);
      expect(() => paid.correct(paid: 20000, reason: ''), throwsStateError);
      final next = PayMonth(paid.correct(paid: 20000, reason: 'receipt'), date);
      expect(next.net, 30000);
      expect(next.recorded, 20000);
      expect(next.corrections.single['before'], 30000);
    },
  );
  test('custom semester dates survive reload and repeated assignment', () {
    final start = DateTime(2027, 1), due = DateTime(2027, 2, 13);
    var p =
        FeePlan(
              id: 'p',
              name: 'College',
              students: const [FeeStudent(id: 's', name: 'Student')],
            )
            .setTerm(due, 'Spring')
            .addFeeType(
              FeeType(
                id: 'f',
                name: 'Tuition',
                frequency: FeeFrequency.perTerm,
                defaultPaise: 500,
              ),
            )
            .addSchedule(
              const FeeSchedule(
                id: 'a',
                name: 'Degree',
                groupKind: FeeGroupKind.classGroup,
                lines: [ScheduleLine(feeTypeId: 'f', paise: 500)],
              ),
            );
    for (var i = 0; i < 2; i++) {
      p = FeePlan.fromJson(p.toJson()).assignSchedule(
        studentIds: ['s'],
        scheduleId: 'a',
        from: start,
        months: 6,
        at: start,
      );
    }
    expect(p.items.single.dueDate, due);
    expect(() => p.setTerm(due, null), throwsArgumentError);
  });
}
