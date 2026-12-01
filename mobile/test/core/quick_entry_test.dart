import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_model.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/agri/quick_entry.dart';

void main() {
  var n = 0;
  String newId() => 'id${n++}';

  QuickEntry entry({String customer = 'Ramesh', String field = 'Main field', String lot = '1', List<double?>? weights, int? rate, int paid = 0}) => QuickEntry(
        customerName: customer,
        customerMobile: '9848012345',
        fieldName: field,
        crop: 'Paddy',
        lotNumber: lot,
        lotDate: DateTime(2026, 11, 20),
        bagWeights: weights ?? [50, 51, null],
        ratePerKgPaise: rate,
        paidPaise: paid,
      );

  setUp(() {
    n = 0;
    AgriStore.testStorage = MemoryAgriStorage();
  });

  test('one entry creates the customer, field, crop period and lot in one save', () async {
    final store = FarmStore(MemoryAgriStorage());
    final problem = await saveQuickEntry(store, entry(rate: 2000, paid: 10000), newId: newId);
    expect(problem, isNull);

    expect((await store.customers()).single.mobile, '9848012345');
    expect((await store.fields()).single.name, 'Main field');
    final period = (await store.periods()).single;
    expect(period.crop, 'Paddy');
    final lot = period.lots.single;
    expect(lot.bagCount, 3);
    expect(lot.weightsComplete, isFalse);
    expect(lot.ratePerKgPaise, 2000);
    expect(lot.paidPaise, 10000);
  });

  test('a second lot for the same customer, field and crop reuses them, matching names without case', () async {
    final store = FarmStore(MemoryAgriStorage());
    await saveQuickEntry(store, entry(weights: [50, 50]), newId: newId);
    final problem = await saveQuickEntry(store, entry(customer: 'ramesh', field: 'MAIN FIELD', lot: '2', weights: [40, 41]), newId: newId);
    expect(problem, isNull);

    expect((await store.customers()), hasLength(1));
    expect((await store.fields()), hasLength(1));
    final period = (await store.periods()).single;
    expect(period.lots.map((l) => l.lotNumber), ['1', '2']);
  });

  test('a repeated lot number is refused and nothing new is written', () async {
    final store = FarmStore(MemoryAgriStorage());
    await saveQuickEntry(store, entry(), newId: newId);
    final problem = await saveQuickEntry(store, entry(lot: '1'), newId: newId);
    expect(problem, isNotNull);
    expect((await store.periods()).single.lots, hasLength(1));
    expect((await store.customers()), hasLength(1));
  });

  test('a payment above the value of a fully weighed lot is refused and nothing is saved', () async {
    final store = FarmStore(MemoryAgriStorage());
    // 100 kg at Rs. 20 per kg is Rs. 2,000 (200000 paise); Rs. 3,000 is too much.
    final problem = await saveQuickEntry(store, entry(weights: [50, 50], rate: 2000, paid: 300000), newId: newId);
    expect(problem, isNotNull);
    expect(await store.customers(), isEmpty);
    expect(await store.periods(), isEmpty);
  });

  test('a payment up to the value of a fully weighed lot is accepted', () async {
    final store = FarmStore(MemoryAgriStorage());
    final problem = await saveQuickEntry(store, entry(weights: [50, 50], rate: 2000, paid: 200000), newId: newId);
    expect(problem, isNull);
    expect((await store.periods()).single.lots.single.balancePaise, 0);
  });

  test('missing customer name, field or crop gives a message and writes nothing', () async {
    final store = FarmStore(MemoryAgriStorage());
    expect(await saveQuickEntry(store, entry(customer: '  '), newId: newId), 'Enter the customer name.');
    expect(await saveQuickEntry(store, entry(field: ''), newId: newId), 'Enter the field name.');
    expect(await store.customers(), isEmpty);
    expect(await store.periods(), isEmpty);
  });

  test('bags heavier than the limit lose the cut, and the net weight and value follow', () async {
    final store = FarmStore(MemoryAgriStorage());
    // Two of the three bags are over 50 kg, so 2 kg is taken off 151.5 kg gross: net 149.5 kg at Rs. 20 per kg.
    final problem = await saveQuickEntry(
      store,
      QuickEntry(
        customerName: 'Ramesh',
        fieldName: 'Main field',
        crop: 'Paddy',
        lotNumber: '1',
        lotDate: DateTime(2026, 11, 20),
        bagWeights: const [50.5, 49, 52],
        ratePerKgPaise: 2000,
        deduction: const DeductionSetting(method: DeductionMethod.overLimit, limitKg: 50, cutKg: 1),
      ),
      newId: newId,
    );
    expect(problem, isNull);
    final lot = (await store.periods()).single.lots.single;
    expect(lot.deductionTotalKg, closeTo(2, 0.0001));
    expect(lot.netKg, closeTo(149.5, 0.0001));
    expect(lot.valuePaise, 299000, reason: '149.5 kg at Rs. 20 per kg is Rs. 2,990');
  });

  test('an over-limit deduction with no limit is refused and nothing is saved', () async {
    final store = FarmStore(MemoryAgriStorage());
    final problem = await saveQuickEntry(
      store,
      QuickEntry(
        customerName: 'Ramesh',
        fieldName: 'Main field',
        crop: 'Paddy',
        lotNumber: '1',
        lotDate: DateTime(2026, 11, 20),
        bagWeights: const [50, 50],
        deduction: const DeductionSetting(method: DeductionMethod.overLimit),
      ),
      newId: newId,
    );
    expect(problem, isNotNull);
    expect(await store.periods(), isEmpty);
  });
}
