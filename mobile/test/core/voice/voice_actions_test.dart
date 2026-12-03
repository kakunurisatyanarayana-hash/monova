import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_hierarchy.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/data_revision.dart';
import 'package:monova_app/core/property_store.dart';
import 'package:monova_app/core/voice/voice_actions.dart';
import 'package:monova_app/core/voice/voice_parser.dart';

void main() {
  final today = DateTime(2026, 12, 1);

  Future<FarmStore> farmWithRavi() async {
    final store = FarmStore(MemoryAgriStorage());
    await store.saveCustomers(const [Customer(id: 'c1', name: 'Ravi')]);
    await store.saveFields(const [Field(id: 'f1', customerId: 'c1', name: 'Ravi')]);
    final lot = newLot(id: 'l1', lotNumber: '1', lotDate: DateTime(2026, 11, 20), bagCount: 10);
    await store.savePeriods([
      CropPeriod(id: 'p1', customerId: 'c1', fieldId: 'f1', crop: 'Paddy', startDate: DateTime(2026, 11, 1), lots: [lot]),
    ]);
    return store;
  }

  test('bags: previews the entry, shows the next lot number, and saves only on confirm', () async {
    final store = await farmWithRavi();
    final command = parseVoice('Ravi ki today 50 bags paddy field Ravi lo add', today: today);
    final plan = await planVoice(command, farm: store, book: const PropertyBook(), today: today);
    expect(plan.problem, isNull);
    expect(plan.canConfirm, isTrue);
    expect(plan.preview.join('\n'), contains('Lot: 2'));

    // Nothing is saved until the commit runs.
    expect((await store.periods()).single.lots, hasLength(1));
    expect(await plan.commit!(), isNull);
    final lots = (await store.periods()).single.lots;
    expect(lots, hasLength(2));
    expect(lots.last.bagCount, 50);
  });

  test('bags: a customer who is not saved is refused, not created', () async {
    final store = await farmWithRavi();
    final command = parseVoice('Suresh ki today 5 bags paddy field Ravi lo add', today: today);
    final plan = await planVoice(command, farm: store, book: const PropertyBook(), today: today);
    expect(plan.problem, contains('No customer called "Suresh"'));
    expect(plan.canConfirm, isFalse);
    expect(await store.customers(), hasLength(1));
  });

  test('bags: missing crop asks a question and does not preview', () async {
    final store = await farmWithRavi();
    final command = parseVoice('Ravi ki today 50 bags field Ravi lo add', today: today);
    final plan = await planVoice(command, farm: store, book: const PropertyBook(), today: today);
    expect(plan.followUps, contains('Which crop: paddy, cotton, maize, chilli, groundnut, turmeric or sugarcane?'));
    expect(plan.commit, isNull);
  });

  test('advance: goes to the latest lot and reduces what is due', () async {
    final store = await farmWithRavi();
    final lot = (await store.periods()).single.lots.single;
    // 10 bags of 100 kg at Rs 20/kg: plenty due for a 5,000 advance.
    var lotWithBalance = setLotRate(lot, 2000);
    for (var i = 1; i <= 10; i++) {
      lotWithBalance = setBagWeight(lotWithBalance, i, 100);
    }
    await store.savePeriods([
      CropPeriod(id: 'p1', customerId: 'c1', fieldId: 'f1', crop: 'Paddy', startDate: DateTime(2026, 11, 1), lots: [lotWithBalance]),
    ]);
    final command = parseVoice('Ravi ki 5000 advance ichanu today', today: today);
    final plan = await planVoice(command, farm: store, book: const PropertyBook(), today: today);
    expect(plan.problem, isNull);
    expect(plan.preview.join('\n'), contains('Goes to: lot 1 of Paddy'));
    expect(await plan.commit!(), isNull);
    final saved = (await store.periods()).single.lots.single;
    expect(saved.payments.single.paise, 500000);
  });

  test('advance: refuses a customer with no harvest lot, instead of guessing', () async {
    final store = FarmStore(MemoryAgriStorage());
    await store.saveCustomers(const [Customer(id: 'c2', name: 'Meena')]);
    final command = parseVoice('Meena ki 500 advance ichanu today', today: today);
    final plan = await planVoice(command, farm: store, book: const PropertyBook(), today: today);
    expect(plan.problem, contains('has no harvest lot yet'));
    expect(plan.canConfirm, isFalse);
  });

  test('pending question answers from saved data and saves nothing', () async {
    final store = await farmWithRavi();
    final command = parseVoice("Ravi's total pending amount entha?", today: today);
    final plan = await planVoice(command, farm: store, book: const PropertyBook(), today: today);
    expect(plan.answer, startsWith('Ravi has'));
    expect(plan.commit, isNull);
  });

  test('vacancy: lists 3-sharing rooms with a free bed, and skips full or other-size rooms', () async {
    final book = PropertyBook(rooms: const [
      Room(id: 'r1', propertyId: 'p', number: '101', beds: 3),
      Room(id: 'r2', propertyId: 'p', number: '102', beds: 2),
      Room(id: 'r3', propertyId: 'p', number: '103', beds: 3, maintenance: true),
    ]);
    final command = parseVoice('which 3 sharing rooms have vacancy', today: today);
    final plan = await planVoice(command, farm: FarmStore(MemoryAgriStorage()), book: book, today: today);
    expect(plan.answer, contains('room 101: 3 beds free'));
    expect(plan.answer, isNot(contains('102')));
    expect(plan.answer, isNot(contains('103')));
  });

  test('open a screen: returns the route and saves nothing', () async {
    final plan = await planVoice(
      parseVoice('open rooms', today: today),
      farm: FarmStore(MemoryAgriStorage()),
      book: const PropertyBook(),
      today: today,
    );
    expect(plan.route, '/property');
    expect(plan.commit, isNull);
    expect(plan.problem, isNull);
  });

  test('a saved bag entry says what was saved and refreshes the open pages', () async {
    final store = await farmWithRavi();
    final plan = await planVoice(
      parseVoice('Ravi ki today 50 bags paddy field Ravi lo add', today: today),
      farm: store,
      book: const PropertyBook(),
      today: today,
    );
    expect(plan.savedText, 'Saved 50 bags for Ravi, Paddy, lot 2.');

    final before = dataRevision.value;
    expect(await plan.commit!(), isNull);
    // markDataChanged waits 250 ms so several saves cause one refresh.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(dataRevision.value, before + 1);
  });

  test('unknown sentence gives a plain message and no commit', () async {
    final plan = await planVoice(
      parseVoice('hello there', today: today),
      farm: FarmStore(MemoryAgriStorage()),
      book: const PropertyBook(),
      today: today,
    );
    expect(plan.problem, isNotNull);
    expect(plan.commit, isNull);
  });
}
