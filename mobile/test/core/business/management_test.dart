import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/staff.dart';
import 'package:monova_app/core/business/dining.dart';
import 'package:monova_app/core/fees/fee_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('pending leave blocks pay, rejected leave does not deduct and approvals apply once', () {
    final date = DateTime(2027, 2, 1);
    final p = PayMonth({'base': 150000, 'rate': 5000}, date);
    final pending = PayMonth(
      p.request(date, DateTime(2027, 2, 2), false, 'Trip', 'a'),
      date,
    );
    expect(pending.net, 150000);
    expect(() => pending.change({}, settle: true), throwsStateError);
    expect(
      () => pending.request(date, date, true, 'duplicate', 'b'),
      throwsStateError,
    );
    expect(PayMonth(pending.decide(0, false, 'b'), date).net, 150000);
    final approved = PayMonth(pending.decide(0, true, 'b'), date);
    expect(approved.net, 140000);
    expect(() => approved.decide(0, true, 'b'), throwsStateError);
    expect(PayMonth(approved.change({}, settle: true), date).recorded, 140000);
  });
  test(
    'academic events overlap across classes but not by duplicate ID and date',
    () {
      final e = {
        'name': 'Final',
        'from': '2027-03-01',
        'to': '2027-03-08',
        'kind': 'biz_exam',
        'group': 'A',
      };
      final p = FeePlan(id: 'a', name: 'College').event('1', e);
      expect(() => p.event('2', e), throwsArgumentError);
      expect(
        () => p.event('3', {...e, 'to': '2027-02-02'}),
        throwsArgumentError,
      );
      final restored = FeePlan.fromJson(
        p.event('2', {...e, 'group': 'B'}).toJson(),
      );
      expect(restored.events.length, 2);
      expect(restored.event('1', null).events.keys.single, '2');
    },
  );
  test('numbered bills and partial returns reverse all tax including rounding, retaining tips', () async {
    final day = DateTime(2027, 3, 31);
    const t = Ticket(
      id: 'sale-1',
      table: '',
      guests: 1,
      invoice: {'series': 'POS'},
      lines: [OrderLine('A', 12345, 3), OrderLine('B', 15000, 1, gst: 1800)],
      charges: BillCharges(gst: 500, tip: 1000),
    );
    await DiningStore.save(t.checkout(Tender.cash, day));
    final first = (await DiningStore.load()).single;
    expect(first.serial, 'POS-I2026-000001');
    await DiningStore.refund(t.id, {'0': 1}, 'test', day);
    await expectLater(
      DiningStore.refund(t.id, {'0': 3}, 'over', day),
      throwsStateError,
    );
    await DiningStore.refund(t.id, {'0': 2, '1': 1}, 'rest', day);
    final all = await DiningStore.load();
    expect(DiningDay(all, day).collected, 0);
    expect(DiningDay(all, day).tips, first.amounts.tip);
    expect(all.fold<int>(0, (n, b) => n + b.amount('cgst', b.amounts.cgst)), 0);
    expect(all.first.serial, 'POS-C2026-000002');
    expect(
      DiningStore.serialFor(all, DateTime(2027, 4), 'POS', false),
      'POS-I2027-000001',
    );
  });
}
