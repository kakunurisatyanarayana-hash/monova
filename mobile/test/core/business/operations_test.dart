import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/operations.dart';
import 'package:monova_app/core/record_backup.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 8, 12, 10);
  var seq = 0;
  DeskEvent apply(
    Desk d,
    Task task, {
    DeskEvent? before,
    int units = 0,
    int amount = 0,
    String note = 'ref',
    Pay? pay,
  }) => change(
    desk: d,
    task: task,
    label: 'A 01',
    id: 'test-event-${++seq}',
    actor: 'device',
    now: now,
    previous: before,
    units: units,
    amount: amount,
    note: note,
    pay:
        pay ?? (needsPayment(task) || task == Task.count ? Pay.cash : Pay.none),
  );
  test('stock receipt, sale and both directions of returns', () {
    final stock = apply(Desk.stock, Task.receive, amount: 300, units: 3);
    final sale = apply(
      Desk.stock,
      Task.sell,
      amount: 400,
      units: 2,
      before: stock,
    );
    final back = apply(
      Desk.stock,
      Task.customerReturn,
      amount: 200,
      units: 1,
      before: sale,
    );
    final vendor = apply(
      Desk.stock,
      Task.vendorReturn,
      amount: 100,
      units: 1,
      before: back,
    );
    expect(vendor.balance, 1);
    expect(vendor.paid, 1);
    expect(DeskBook([sale, stock, back, vendor]).total(now, Pay.cash), 0);
    expect(
      () => apply(Desk.stock, Task.sell, before: vendor, amount: 10, units: 2),
      throwsStateError,
    );
    expect(
      () => apply(
        Desk.stock,
        Task.customerReturn,
        before: vendor,
        amount: 10,
        units: 2,
      ),
      throwsStateError,
    );
  });
  test('school payment limits, partial refunds and tender breakdown', () {
    final charge = apply(Desk.fees, Task.charge, amount: 3000);
    final paid = apply(
      Desk.fees,
      Task.collect,
      before: charge,
      amount: 2000,
      pay: Pay.upi,
    );
    final refund = apply(Desk.fees, Task.refund, before: paid, amount: 500);
    expect(refund.balance, 1500);
    expect(refund.paid, 1500);
    expect(
      () => apply(Desk.fees, Task.refund, before: refund, amount: 1501),
      throwsStateError,
    );
    expect(
      () => apply(Desk.fees, Task.collect, before: paid, amount: 1001),
      throwsStateError,
    );
    final b = DeskBook([charge, paid, refund]);
    expect(b.total(now, Pay.upi), 2000);
    expect(b.total(now, Pay.cash), -500);
    expect(b.total(now.add(const Duration(days: 1)), Pay.cash), 0);
  });
  test('table settlement cannot be repeated or short paid', () {
    final a = apply(Desk.tables, Task.order, amount: 500);
    final b = apply(Desk.tables, Task.order, before: a, amount: 600);
    final c = apply(Desk.tables, Task.serve, before: b);
    expect(
      () => apply(Desk.tables, Task.checkout, before: c, amount: 500),
      throwsStateError,
    );
    final settled = apply(Desk.tables, Task.checkout, before: c, amount: 1100);
    expect(settled.state, 'free');
    expect(
      () => apply(Desk.tables, Task.checkout, before: settled, amount: 1100),
      throwsStateError,
    );
  });
  test('reservation cannot be overwritten and checkout frees a room', () {
    final a = apply(Desk.rooms, Task.reserve);
    expect(() => apply(Desk.rooms, Task.reserve, before: a), throwsStateError);
    final b = apply(Desk.rooms, Task.arrive, before: a);
    expect(() => apply(Desk.rooms, Task.cancel, before: b), throwsStateError);
    expect(
      apply(Desk.rooms, Task.depart, before: b, amount: 40000).state,
      'free',
    );
  });
  test(
    'duplicate and stale register writes rejected, backup preserved',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = DeskStore(Desk.fees);
      final first = apply(Desk.fees, Task.charge, amount: 1000);
      await store.save(first);
      await expectLater(store.save(first), throwsStateError);
      final p = apply(Desk.fees, Task.collect, before: first, amount: 600);
      await store.save(p);
      await expectLater(
        store.save(apply(Desk.fees, Task.collect, before: first, amount: 500)),
        throwsStateError,
      );
      final saved = await readRecords();
      expect(saved[operationsKey], hasLength(2));
      await writeRecords(saved);
      expect((await store.local()).heads.values.single.balance, 400);
    },
  );
  test('exact decimal conversion and duplicate label normalization', () {
    expect(readPaise('10.05'), 1005);
    expect(readPaise('10.5'), 1050);
    expect(readPaise('1.234'), isNull);
    expect(readPaise('-1'), isNull);
    expect(resourceKey('A  01'), resourceKey(' a 01 '));
  });
}
