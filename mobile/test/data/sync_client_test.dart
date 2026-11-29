import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/sync/sync_transport.dart';
import 'package:monova_app/data/db/monova_database.dart';
import 'package:monova_app/data/db/outbox_repository.dart';
import 'package:monova_app/data/db/sync_client.dart';

/// Plays the server's part. Each push and pull returns the next scripted answer, and every request is recorded.
class FakeTransport implements SyncTransport {
  final List<Map<String, dynamic>> pushAnswers = [];
  final List<Map<String, dynamic>> pullAnswers = [];
  final List<String> requests = [];
  Object? failWith;

  @override
  Future<Map<String, dynamic>> postJson(String path, Map<String, dynamic> body) async {
    requests.add('POST $path');
    if (failWith != null) throw failWith!;
    return pushAnswers.removeAt(0);
  }

  @override
  Future<Map<String, dynamic>> getJson(String path, Map<String, String> query) async {
    requests.add('GET $path after=${query['after']}');
    if (failWith != null) throw failWith!;
    return pullAnswers.removeAt(0);
  }
}

const customerId = '11111111-1111-4111-8111-111111111111';
const billId = '22222222-2222-4222-8222-222222222222';

Map<String, dynamic> customerData({String name = 'Ravi'}) => {
      'name': name,
      'phone': '',
      'annualRatePercent': 24,
      'interestMethod': 'perBill',
      'creditMonths': 1,
      'creditDays': 0,
      'partyType': 'customer',
      'iOwe': false,
      'compound': false,
      'noteBase64': '',
      'noteCaption': '',
    };

void main() {
  late MonovaDatabase db;
  late OutboxRepository outbox;
  late FakeTransport transport;
  late MemorySyncCursor cursor;
  late SyncClient client;

  setUp(() {
    db = MonovaDatabase(NativeDatabase.memory());
    outbox = OutboxRepository(db);
    transport = FakeTransport();
    cursor = MemorySyncCursor();
    client = SyncClient(db: db, transport: transport, cursor: cursor, outbox: outbox);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> addLocalCustomer({String name = 'Ravi', int version = 0}) async {
    await db.into(db.customers).insert(CustomersCompanion(id: const Value(customerId), name: Value(name)));
    await outbox.add(entity: 'customer', recordId: customerId, baseVersion: version, payload: customerData(name: name));
  }

  test('an applied change leaves the queue and takes the server version', () async {
    await addLocalCustomer();
    transport.pushAnswers.add({
      'results': [
        {'eventId': (await db.select(db.outbox).getSingle()).eventId, 'status': 'applied', 'version': 1},
      ],
    });
    transport.pullAnswers.add({'changes': [], 'cursor': 0});

    final report = await client.syncOnce();

    expect(report.sent, 1);
    expect(await outbox.pending(), isEmpty);
    expect((await db.select(db.customers).getSingle()).version, 1);
  });

  test('a conflict stays in the queue for the owner and does not change the local record', () async {
    await addLocalCustomer();
    final eventId = (await db.select(db.outbox).getSingle()).eventId;
    transport.pushAnswers.add({
      'results': [
        {'eventId': eventId, 'status': 'conflict', 'serverVersion': 2, 'message': 'Changed on another device.'},
      ],
    });
    transport.pullAnswers.add({'changes': [], 'cursor': 0});

    final report = await client.syncOnce();

    expect(report.conflicts, 1);
    expect(report.needsAttention, isTrue);
    expect(await outbox.pending(), isEmpty);
    final attention = await outbox.needsAttention();
    expect(attention.single.status, OutboxStatus.conflict);
    expect(attention.single.message, 'Changed on another device.');
    expect((await db.select(db.customers).getSingle()).name, 'Ravi');
  });

  test('when the phone is offline the queue is kept and the error reaches the caller', () async {
    await addLocalCustomer();
    transport.failWith = const SyncOffline('No connection to the server.');

    await expectLater(client.syncOnce(), throwsA(isA<SyncOffline>()));
    expect(await outbox.pending(), hasLength(1));
  });

  test('a pull writes customers, bills and payments, keeps versions, and moves the cursor', () async {
    transport.pullAnswers.add({
      'changes': [
        {'seq': 1, 'entity': 'customer', 'id': customerId, 'version': 3, 'deleted': false, 'data': customerData(name: 'Asha')},
        {
          'seq': 2,
          'entity': 'bill',
          'id': billId,
          'version': 1,
          'deleted': false,
          'data': {'customerId': customerId, 'date': '2026-01-05', 'billerName': 'Asha', 'description': 'Urea', 'amountPaise': 100000, 'finalPaise': 100000, 'notes': ''},
        },
        {
          'seq': 3,
          'entity': 'payment',
          'id': '33333333-3333-4333-8333-333333333333',
          'version': 1,
          'deleted': false,
          'data': {'customerId': customerId, 'billId': billId, 'date': '2026-02-01', 'paise': 30000, 'note': 'Part'},
        },
      ],
      'cursor': 3,
    });
    transport.pullAnswers.add({'changes': [], 'cursor': 3});

    final report = await client.syncOnce();

    expect(report.pulled, 3);
    expect(await cursor.read(), 3);
    final customer = await db.select(db.customers).getSingle();
    expect(customer.name, 'Asha');
    expect(customer.version, 3);
    final bill = await db.select(db.bills).getSingle();
    expect(bill.amountCents, 100000);
    final payment = await db.select(db.payments).getSingle();
    expect(payment.billId, billId);
    expect(payment.cents, 30000);
    expect(transport.requests, ['GET /v1/sync/pull after=0']);
  });

  test('a pulled change does not overwrite a record that has an unsent change on this phone', () async {
    await addLocalCustomer(name: 'Local edit');
    transport.pushAnswers.add({'results': []});
    transport.pullAnswers.add({
      'changes': [
        {'seq': 5, 'entity': 'customer', 'id': customerId, 'version': 4, 'deleted': false, 'data': customerData(name: 'Server edit')},
      ],
      'cursor': 5,
    });
    transport.pullAnswers.add({'changes': [], 'cursor': 5});

    final report = await client.syncOnce();

    expect(report.pulled, 0);
    expect((await db.select(db.customers).getSingle()).name, 'Local edit');
    expect(await outbox.pending(), hasLength(1));
  });

  test('a deleted customer is removed locally with its bills', () async {
    await db.into(db.customers).insert(CustomersCompanion(id: const Value(customerId), name: const Value('Ravi')));
    await db.into(db.bills).insert(BillsCompanion(
          id: const Value(billId),
          customerId: const Value(customerId),
          date: const Value('2026-01-05'),
          amountCents: const Value(100),
          finalCents: const Value(100),
        ));
    transport.pullAnswers.add({
      'changes': [
        {'seq': 9, 'entity': 'customer', 'id': customerId, 'version': 4, 'deleted': true, 'data': customerData()},
      ],
      'cursor': 9,
    });
    transport.pullAnswers.add({'changes': [], 'cursor': 9});

    await client.syncOnce();

    expect(await db.select(db.customers).get(), isEmpty);
    expect(await db.select(db.bills).get(), isEmpty);
  });

  test('a repeated pull with nothing new changes nothing', () async {
    transport.pullAnswers.add({'changes': [], 'cursor': 0});
    final report = await client.syncOnce();
    expect(report.pulled, 0);
    expect(report.sent, 0);
    expect(transport.requests, ['GET /v1/sync/pull after=0']);
  });
}
