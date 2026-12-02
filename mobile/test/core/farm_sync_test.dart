import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_hierarchy.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/agri/farm_sync.dart';
import 'package:monova_app/core/sync/sync_transport.dart';

/// A fake server: push answers come from [pushResponses] in order, pull pages from [pullPages].
class FakeTransport implements SyncTransport {
  FakeTransport({this.pushResponses = const [], this.pullPages = const []});

  final List<Map<String, dynamic>> pushResponses;
  final List<Map<String, dynamic>> pullPages;
  final pushes = <Map<String, dynamic>>[];
  int _push = 0;
  int _pull = 0;

  @override
  Future<Map<String, dynamic>> postJson(String path, Map<String, dynamic> body) async {
    pushes.add(body);
    return pushResponses[_push++];
  }

  @override
  Future<Map<String, dynamic>> getJson(String path, Map<String, String> query) async {
    if (_pull < pullPages.length) return pullPages[_pull++];
    return {'changes': <dynamic>[], 'cursor': 0};
  }
}

Map<String, dynamic> _customer(String id, String name) => {'id': id, 'name': name, 'mobile': '', 'village': '', 'notes': '', 'active': true};

void main() {
  late MemoryAgriStorage storage;

  setUp(() {
    storage = MemoryAgriStorage();
    AgriStore.testStorage = storage;
    farmSyncOverride = true;
  });

  tearDown(() {
    farmSyncOverride = null;
    AgriStore.testStorage = null;
  });

  test('the difference between two saved lists is the new, edited and removed records', () {
    final changes = diffFarmRecords(
      'customer',
      [_customer('a', 'Ramesh'), _customer('b', 'Suresh')],
      [_customer('a', 'Ramesh Kumar'), _customer('c', 'Lakshmi')],
    );
    expect(changes.map((c) => c.key).toList(), ['customer:a', 'customer:c', 'customer:b']);
    expect(changes.firstWhere((c) => c.key == 'customer:b').deleted, isTrue);
    expect(changes.firstWhere((c) => c.key == 'customer:a').record!['name'], 'Ramesh Kumar');
  });

  test('saving a farm record queues it for the server, and a second save to the same record keeps one entry', () async {
    final store = FarmStore(storage);
    await store.saveCustomers(const [Customer(id: 'c1', name: 'Ramesh')]);
    var out = await FarmSyncState(storage).outbox();
    expect(out, hasLength(1));
    expect(out.single['key'], 'customer:c1');
    expect(out.single['baseVersion'], 0);

    await store.saveCustomers(const [Customer(id: 'c1', name: 'Ramesh Kumar')]);
    out = await FarmSyncState(storage).outbox();
    expect(out, hasLength(1), reason: 'the newer change replaces the older unsent one');
    expect(out.single['record'], containsPair('name', 'Ramesh Kumar'));
  });

  test('with sync off, nothing is queued', () async {
    farmSyncOverride = false;
    await FarmStore(storage).saveCustomers(const [Customer(id: 'c1', name: 'Ramesh')]);
    expect(await FarmSyncState(storage).outbox(), isEmpty);
  });

  test('an accepted change leaves the outbox and remembers the server version', () async {
    await FarmStore(storage).saveCustomers(const [Customer(id: 'c1', name: 'Ramesh')]);
    final eventId = (await FarmSyncState(storage).outbox()).single['eventId'];
    final transport = FakeTransport(pushResponses: [
      {
        'results': [
          {'eventId': eventId, 'status': 'applied', 'version': 1},
        ],
      },
    ]);

    final report = await FarmSyncState(storage).syncOnce(transport);
    expect(report.sent, 1);
    expect(await FarmSyncState(storage).outbox(), isEmpty);
    expect((await FarmSyncState(storage).versions())['customer:c1'], 1);
    expect(transport.pushes.single['events'], isNotEmpty);
  });

  test('a change another phone beat is kept as a conflict, and keeping mine sends it again from the server version', () async {
    await FarmStore(storage).saveCustomers(const [Customer(id: 'c1', name: 'Ramesh')]);
    final eventId = (await FarmSyncState(storage).outbox()).single['eventId'];
    final transport = FakeTransport(pushResponses: [
      {
        'results': [
          {'eventId': eventId, 'status': 'conflict', 'serverVersion': 3, 'message': 'Changed on another device.'},
        ],
      },
    ]);

    final report = await FarmSyncState(storage).syncOnce(transport);
    expect(report.conflicts, 1);
    final conflicts = await FarmSyncState(storage).conflicts();
    expect(conflicts.single['key'], 'customer:c1');
    expect(conflicts.single['serverVersion'], 3);

    await FarmSyncState(storage).keepMine('customer:c1');
    final out = await FarmSyncState(storage).outbox();
    expect(out.single['baseVersion'], 3);
    expect(await FarmSyncState(storage).conflicts(), isEmpty);
  });

  test('a pulled change is saved on this phone, and a record with an unsent change here is left alone', () async {
    // c2 has an unsent change here, so the server's version of c2 must not overwrite it.
    await FarmStore(storage).saveCustomers(const [Customer(id: 'c2', name: 'Local name')]);
    final transport = FakeTransport(
      pushResponses: [
        {'results': <dynamic>[]},
      ],
      pullPages: [
        {
          'changes': [
            {
              'entity': 'farm',
              'deleted': false,
              'version': 2,
              'data': {'kind': 'customer', 'key': 'customer:c9', 'record': _customer('c9', 'From the server')},
            },
            {
              'entity': 'farm',
              'deleted': false,
              'version': 5,
              'data': {'kind': 'customer', 'key': 'customer:c2', 'record': _customer('c2', 'Server name')},
            },
          ],
          'cursor': 7,
        },
      ],
    );

    final report = await FarmSyncState(storage).syncOnce(transport);
    expect(report.pulled, 1);
    final names = {for (final c in await FarmStore(storage).customers()) c.id: c.name};
    expect(names['c9'], 'From the server');
    expect(names['c2'], 'Local name');
    expect(await FarmSyncState(storage).outbox(), hasLength(1), reason: 'c2 is still waiting to be sent');
    expect(await FarmSyncState(storage).cursor(), 7);
  });

  test('a pulled delete removes the record from this phone', () async {
    await FarmStore(storage).saveCustomers(const [Customer(id: 'c3', name: 'Gone soon')]);
    // Let the change go to the server first, so nothing is pending for c3.
    final eventId = (await FarmSyncState(storage).outbox()).single['eventId'];
    final transport = FakeTransport(
      pushResponses: [
        {
          'results': [
            {'eventId': eventId, 'status': 'applied', 'version': 1},
          ],
        },
      ],
      pullPages: [
        {
          'changes': [
            {
              'entity': 'farm',
              'deleted': true,
              'version': 2,
              'data': {'kind': 'customer', 'key': 'customer:c3', 'record': null},
            },
          ],
          'cursor': 9,
        },
      ],
    );
    await FarmSyncState(storage).syncOnce(transport);
    expect(await FarmStore(storage).customers(), isEmpty);
  });
}
