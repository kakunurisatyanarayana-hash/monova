import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/sync/sync_transport.dart';
import 'monova_database.dart';
import 'outbox_repository.dart';

/// Where the last pulled position is kept, so a pull continues from there after a restart.
abstract class SyncCursor {
  Future<int> read();
  Future<void> write(int value);
}

class PrefsSyncCursor implements SyncCursor {
  static const _key = 'monova.sync.cursor';

  @override
  Future<int> read() async => (await SharedPreferences.getInstance()).getInt(_key) ?? 0;

  @override
  Future<void> write(int value) async => (await SharedPreferences.getInstance()).setInt(_key, value);
}

class MemorySyncCursor implements SyncCursor {
  int _value = 0;

  @override
  Future<int> read() async => _value;

  @override
  Future<void> write(int value) async => _value = value;
}

/// What one sync run did.
class SyncReport {
  const SyncReport({this.sent = 0, this.conflicts = 0, this.rejected = 0, this.pulled = 0});
  final int sent;
  final int conflicts;
  final int rejected;
  final int pulled;

  bool get needsAttention => conflicts > 0 || rejected > 0;
}

/// Sends the phone's queued changes to the server and brings the server's changes back.
///
/// Rules:
///  - Push first, then pull. Nothing is removed from the queue until the server confirms it.
///  - A conflict or rejection stays in the queue for the owner to resolve; it is not retried blindly.
///  - A pulled change never overwrites a record that still has an unsent change on this phone.
///  - If the phone is offline, the queue stays as it is and the error is returned to the caller.
class SyncClient {
  SyncClient({
    required this.db,
    required this.transport,
    required this.cursor,
    OutboxRepository? outbox,
  }) : outbox = outbox ?? OutboxRepository(db);

  final MonovaDatabase db;
  final SyncTransport transport;
  final SyncCursor cursor;
  final OutboxRepository outbox;

  static const batchSize = 200;
  bool _running = false;

  /// One full run: push the queue, then pull. Throws [SyncOffline] or [SyncServerError] when it cannot finish.
  Future<SyncReport> syncOnce() async {
    if (_running) return const SyncReport();
    _running = true;
    try {
      final pushed = await _push();
      final pulled = await _pull();
      return SyncReport(
        sent: pushed.sent,
        conflicts: pushed.conflicts,
        rejected: pushed.rejected,
        pulled: pulled,
      );
    } finally {
      _running = false;
    }
  }

  Future<SyncReport> _push() async {
    var sent = 0;
    var conflicts = 0;
    var rejected = 0;
    while (true) {
      final batch = await outbox.pending(limit: batchSize);
      if (batch.isEmpty) break;

      final response = await transport.postJson('/v1/sync/push', {
        'events': [
          for (final row in batch)
            {
              'eventId': row.eventId,
              'entity': row.entity,
              'id': row.recordId,
              'baseVersion': row.baseVersion,
              'deleted': row.deleted,
              'data': payloadOf(row),
            },
        ],
      });

      final results = (response['results'] as List?) ?? const [];
      final answered = <String>{};
      for (final raw in results) {
        final result = Map<String, dynamic>.from(raw as Map);
        final eventId = '${result['eventId']}';
        final status = '${result['status']}';
        answered.add(eventId);
        switch (status) {
          case 'applied':
          case 'duplicate':
            final row = batch.firstWhere((r) => r.eventId == eventId);
            final version = result['version'];
            if (version is num && row.entity != 'edit') {
              await _setVersion(row.entity, row.recordId, version.toInt());
            }
            await outbox.recordResult(eventId, OutboxStatus.sent);
            sent++;
          case 'conflict':
            await outbox.recordResult(eventId, OutboxStatus.conflict, message: '${result['message'] ?? 'Changed on another device.'}');
            conflicts++;
          case 'rejected':
            await outbox.recordResult(eventId, OutboxStatus.rejected, message: '${result['message'] ?? 'The server did not accept this.'}');
            rejected++;
        }
      }

      // Events the server did not answer for stay pending, so the next run sends them again.
      if (answered.length < batch.length) break;
      if (batch.length < batchSize) break;
    }
    return SyncReport(sent: sent, conflicts: conflicts, rejected: rejected);
  }

  Future<int> _pull() async {
    var after = await cursor.read();
    var applied = 0;
    while (true) {
      final response = await transport.getJson('/v1/sync/pull', {'after': '$after', 'limit': '$batchSize'});
      final changes = (response['changes'] as List?) ?? const [];
      await db.transaction(() async {
        for (final raw in changes) {
          if (await _apply(Map<String, dynamic>.from(raw as Map))) applied++;
        }
      });
      final next = ((response['cursor'] as num?) ?? after).toInt();
      await cursor.write(next);
      after = next;
      if (changes.length < batchSize) break;
    }
    return applied;
  }

  /// Writes one server change into the local tables. Returns false when it was skipped.
  Future<bool> _apply(Map<String, dynamic> change) async {
    final entity = '${change['entity']}';
    final id = '${change['id']}';
    final deleted = change['deleted'] == true;
    final version = ((change['version'] as num?) ?? 1).toInt();
    final data = Map<String, dynamic>.from((change['data'] as Map?) ?? const {});

    // A record with an unsent change here keeps the phone's version; the server will report the conflict on push.
    if (entity != 'edit' && await _hasPendingChange(id)) return false;

    switch (entity) {
      case 'customer':
        if (deleted) {
          await (db.delete(db.customers)..where((c) => c.id.equals(id))).go();
          return true;
        }
        await db.into(db.customers).insertOnConflictUpdate(CustomersCompanion(
              id: Value(id),
              name: Value('${data['name'] ?? ''}'),
              phone: Value('${data['phone'] ?? ''}'),
              annualRatePercent: Value(((data['annualRatePercent'] as num?) ?? 0).toDouble()),
              interestMethod: Value('${data['interestMethod'] ?? 'perBill'}'),
              creditMonths: Value(((data['creditMonths'] as num?) ?? 1).toInt()),
              creditDays: Value(((data['creditDays'] as num?) ?? 0).toInt()),
              partyType: Value('${data['partyType'] ?? 'customer'}'),
              iOwe: Value(data['iOwe'] == true),
              compound: Value(data['compound'] == true),
              noteBase64: Value('${data['noteBase64'] ?? ''}'),
              noteCaption: Value('${data['noteCaption'] ?? ''}'),
              version: Value(version),
            ));
        return true;
      case 'bill':
        if (deleted) {
          await (db.delete(db.bills)..where((b) => b.id.equals(id))).go();
          return true;
        }
        await db.into(db.bills).insertOnConflictUpdate(BillsCompanion(
              id: Value(id),
              customerId: Value('${data['customerId']}'),
              date: Value('${data['date']}'),
              billerName: Value('${data['billerName'] ?? ''}'),
              description: Value('${data['description'] ?? ''}'),
              amountCents: Value(((data['amountPaise'] as num?) ?? 0).toInt()),
              finalCents: Value(((data['finalPaise'] as num?) ?? 0).toInt()),
              notes: Value('${data['notes'] ?? ''}'),
              version: Value(version),
            ));
        return true;
      case 'payment':
        if (deleted) {
          await (db.delete(db.payments)..where((p) => p.id.equals(id))).go();
          return true;
        }
        final billId = data['billId'];
        await db.into(db.payments).insertOnConflictUpdate(PaymentsCompanion(
              id: Value(id),
              customerId: Value('${data['customerId']}'),
              billId: Value(billId is String && billId.isNotEmpty ? billId : null),
              date: Value('${data['date']}'),
              cents: Value(((data['paise'] as num?) ?? 0).toInt()),
              note: Value('${data['note'] ?? ''}'),
              version: Value(version),
            ));
        return true;
      case 'edit':
        // History is only added. An edit already here is left as it is.
        await db.into(db.edits).insert(
              EditsCompanion(
                id: Value(id),
                targetKind: Value('${data['targetKind']}'),
                targetId: Value('${data['targetId']}'),
                at: Value('${data['at']}'),
                reason: Value('${data['reason']}'),
                before: Value('${data['before'] ?? ''}'),
                after: Value('${data['after'] ?? ''}'),
              ),
              mode: InsertMode.insertOrIgnore,
            );
        return true;
    }
    return false;
  }

  Future<bool> _hasPendingChange(String recordId) async {
    final rows = await (db.select(db.outbox)
          ..where((o) => o.recordId.equals(recordId) & o.status.equals(OutboxStatus.pending)))
        .get();
    return rows.isNotEmpty;
  }

  Future<void> _setVersion(String entity, String id, int version) async {
    switch (entity) {
      case 'customer':
        await (db.update(db.customers)..where((c) => c.id.equals(id))).write(CustomersCompanion(version: Value(version)));
      case 'bill':
        await (db.update(db.bills)..where((b) => b.id.equals(id))).write(BillsCompanion(version: Value(version)));
      case 'payment':
        await (db.update(db.payments)..where((p) => p.id.equals(id))).write(PaymentsCompanion(version: Value(version)));
    }
  }
}
