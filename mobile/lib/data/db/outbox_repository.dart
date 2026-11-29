import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';

import 'monova_database.dart';

/// Statuses of an outbox row.
abstract final class OutboxStatus {
  static const pending = 'pending';
  static const sent = 'sent';
  static const conflict = 'conflict';
  static const rejected = 'rejected';
}

/// A new random id (UUID version 4) for one change. The server uses it to ignore repeats.
String newEventId([math.Random? random]) {
  final r = random ?? math.Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40; // version 4
  b[8] = (b[8] & 0x3f) | 0x80; // variant
  String hex(int from, int to) => [for (var i = from; i < to; i++) b[i].toRadixString(16).padLeft(2, '0')].join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

/// The queue of changes waiting for the server. Every local save of a customer, bill, payment or edit adds one row here
/// in the same transaction, so a change is never saved without being queued.
class OutboxRepository {
  OutboxRepository(this.db, {DateTime Function()? clock, math.Random? random})
    : _clock = clock ?? DateTime.now,
      _random = random;

  final MonovaDatabase db;
  final DateTime Function() _clock;
  final math.Random? _random;

  /// Queues one change. [baseVersion] is the record's version as this phone last saw it (0 for a new record).
  /// Returns the new event id.
  Future<String> add({
    required String entity,
    required String recordId,
    required int baseVersion,
    required Map<String, dynamic> payload,
    bool deleted = false,
  }) async {
    final eventId = newEventId(_random);
    await db
        .into(db.outbox)
        .insert(
          OutboxCompanion(
            eventId: Value(eventId),
            entity: Value(entity),
            recordId: Value(recordId),
            baseVersion: Value(baseVersion),
            deleted: Value(deleted),
            payload: Value(jsonEncode(payload)),
            status: const Value(OutboxStatus.pending),
            createdAt: Value(_clock().toUtc().toIso8601String()),
          ),
        );
    return eventId;
  }

  /// Changes still to send, oldest first. Conflicts and rejections are not included.
  Future<List<OutboxRow>> pending({int limit = 200}) =>
      (db.select(db.outbox)
            ..where((o) => o.status.equals(OutboxStatus.pending))
            ..orderBy([(o) => OrderingTerm.asc(o.createdAt), (o) => OrderingTerm.asc(o.eventId)])
            ..limit(limit))
          .get();

  /// Changes the server could not apply and the owner must look at (conflicts and rejections).
  Future<List<OutboxRow>> needsAttention() =>
      (db.select(db.outbox)
            ..where((o) => o.status.isIn([OutboxStatus.conflict, OutboxStatus.rejected]))
            ..orderBy([(o) => OrderingTerm.asc(o.createdAt)]))
          .get();

  Future<int> pendingCount() async {
    final rows = await pending(limit: 100000);
    return rows.length;
  }

  /// Records the server's answer for one change. A sent change is removed from the queue.
  Future<void> recordResult(String eventId, String status, {String message = ''}) async {
    if (status == OutboxStatus.sent) {
      await (db.delete(db.outbox)..where((o) => o.eventId.equals(eventId))).go();
      return;
    }
    await (db.update(db.outbox)..where((o) => o.eventId.equals(eventId))).write(
      OutboxCompanion(status: Value(status), message: Value(message)),
    );
  }
}

/// The payload of a queued change as a map.
Map<String, dynamic> payloadOf(OutboxRow row) => Map<String, dynamic>.from(jsonDecode(row.payload) as Map);
