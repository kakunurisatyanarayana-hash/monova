import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/data/db/monova_database.dart';
import 'package:monova_app/data/db/outbox_repository.dart';

void main() {
  late MonovaDatabase db;
  late OutboxRepository outbox;
  var tick = 0;

  setUp(() {
    db = MonovaDatabase(NativeDatabase.memory());
    tick = 0;
    // Each change gets a later time, so the order is easy to check.
    outbox = OutboxRepository(
      db,
      clock: () => DateTime.utc(2026, 1, 1).add(Duration(seconds: tick++)),
      random: math.Random(7),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('a new event id is a UUID version 4', () {
    final id = newEventId(math.Random(1));
    expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(id), isTrue, reason: id);
  });

  test('changes are queued oldest first and keep their payload', () async {
    await outbox.add(entity: 'customer', recordId: 'c1', baseVersion: 0, payload: {'name': 'Ravi'});
    await outbox.add(entity: 'bill', recordId: 'b1', baseVersion: 0, payload: {'customerId': 'c1', 'amountPaise': 100000});
    final rows = await outbox.pending();
    expect(rows.map((r) => r.entity), ['customer', 'bill']);
    expect(payloadOf(rows.last)['amountPaise'], 100000);
    expect(await outbox.pendingCount(), 2);
  });

  test('a sent change leaves the queue', () async {
    final id = await outbox.add(entity: 'customer', recordId: 'c1', baseVersion: 0, payload: {'name': 'Ravi'});
    await outbox.recordResult(id, OutboxStatus.sent);
    expect(await outbox.pending(), isEmpty);
    expect(await db.select(db.outbox).get(), isEmpty);
  });

  test('a conflict or rejection stays for the owner, out of the send queue', () async {
    final conflict = await outbox.add(entity: 'customer', recordId: 'c1', baseVersion: 0, payload: {'name': 'Ravi'});
    final rejected = await outbox.add(entity: 'bill', recordId: 'b9', baseVersion: 0, payload: {'customerId': 'x'});
    await outbox.recordResult(conflict, OutboxStatus.conflict, message: 'Changed on another device');
    await outbox.recordResult(rejected, OutboxStatus.rejected, message: 'Customer missing');

    expect(await outbox.pending(), isEmpty);
    final attention = await outbox.needsAttention();
    expect(attention.map((r) => r.status), [OutboxStatus.conflict, OutboxStatus.rejected]);
    expect(attention.first.message, 'Changed on another device');
  });

  test('a deleted change keeps its delete flag', () async {
    await outbox.add(entity: 'customer', recordId: 'c1', baseVersion: 3, payload: {}, deleted: true);
    final row = (await outbox.pending()).single;
    expect(row.deleted, isTrue);
    expect(row.baseVersion, 3);
  });
}
