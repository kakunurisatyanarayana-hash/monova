import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../entry_store.dart';
import '../fees/fee_store.dart';
import '../property_store.dart';
import 'dining.dart';
import 'operations.dart';

/// One projection per immutable source identity. Never infer identity from a
/// name, amount or date. Projections do not participate in register totals.
class SourceRow {
  SourceRow(this.id, this.label, this.value, this.other, this.status);
  final String id, label, status;
  final int value, other;
  static String key(List<String> ids) =>
      base64Url.encode(utf8.encode(jsonEncode(ids))).replaceAll('=', '');
  RowData get fields => {
    'label': label,
    'value': value,
    'other': other,
    'status': status,
  };
  factory SourceRow.read(String id, RowData data) => SourceRow(
    id,
    data['label'],
    data['value'],
    data['other'],
    data['status'],
  );
}

Future<List<SourceRow>> originals(Desk desk) async {
  final today = DateTime.now();
  final rows = <String, SourceRow>{};
  void add(
    List<String> ids,
    String label,
    int value,
    int other,
    String status,
  ) {
    final id = SourceRow.key(ids);
    final row = SourceRow(id, label, value, other, status);
    if (ids.any((e) => e.isEmpty) ||
        (rows.containsKey(id) && !mapEquals(rows[id]!.fields, row.fields))) {
      throw StateError('conflict');
    }
    rows[id] = row;
  }

  switch (desk) {
    case Desk.stock:
      for (final p in await EntryStore.loadPurchases()) {
        add([p.id], p.name, p.cents, p.date.millisecondsSinceEpoch, 'purchase');
      }
    case Desk.fees:
      for (final p in await FeeStore.loadPlans()) {
        final summaries = p.summariesFor(today);
        for (final s in p.students) {
          final balance = summaries[s.id]!;
          add(
            [p.id, s.id],
            '${p.name} · ${s.displayName}',
            balance.outstandingPaise,
            balance.paidPaise,
            'student',
          );
        }
      }
    case Desk.rooms:
      final book = await PropertyStore.load();
      for (final r in book.rooms.where((r) => !r.archived)) {
        final snap = snapshotRoom(r, book.tenancies, today);
        add(
          [r.propertyId, r.id],
          '${book.propertyById(r.propertyId)?.name ?? ''} · ${r.number}',
          snap.availableBeds,
          r.beds,
          snap.status.name,
        );
      }
    case Desk.tables:
      for (final t in await DiningStore.load()) {
        add(
          [t.id],
          '${t.table} · #${t.id}',
          t.isReturn ? t.total : t.amounts.received,
          t.guests,
          t.isReturn ? 'return' : t.tender?.name ?? 'open',
        );
      }
  }
  return rows.values.toList();
}

/// Only for writes checked by stable ID and prior version. The first commit
/// may have succeeded even if its response never reached the device.
Future<T> retryRegisterLink<T>(Future<T> Function() attempt) async {
  try {
    return await attempt();
  } on FirebaseException catch (error) {
    if (error.code != 'deadline-exceeded' && error.code != 'unavailable') {
      rethrow;
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return attempt();
  }
}

extension RegisterLinks on DeskStore {
  Future<bool> _commit(Future<bool> Function(Transaction) operation) =>
      retryRegisterLink(() {
        if (actor != owner) throw StateError('invalid');
        return db.runTransaction(operation);
      });

  CollectionReference<RowData> get links =>
      org.collection(desk.name).doc('links').collection('records');
  Stream<List<SourceRow>> linked() => links
      .snapshots(includeMetadataChanges: true)
      .where((s) => !s.metadata.isFromCache && !s.metadata.hasPendingWrites)
      .map((s) => s.docs.map((d) => SourceRow.read(d.id, d.data())).toList());

  /// Compare against the version the owner saw. Concurrent changes require
  /// a refresh. A retry after a successful write is a no-op.
  Future<bool> publish(SourceRow? before, SourceRow? after) async {
    if (actor != owner ||
        (before != null && after != null && before.id != after.id)) {
      throw StateError('invalid');
    }
    final ref = links.doc((after ?? before!).id);
    return _commit((tx) async {
      final data = (await tx.get(ref)).data()?..remove('at');
      if (mapEquals(data, after?.fields)) return false;
      if (!mapEquals(data, before?.fields)) throw StateError('stale');
      if (after == null) {
        tx.delete(ref);
      } else {
        tx.set(ref, {...after.fields, 'at': FieldValue.serverTimestamp()});
      }
      return true;
    });
  }

  /// Append a device's history in predecessor order, including original dates.
  /// A retry resumes after the last committed event. Divergent heads stop here.
  Future<int> transfer(List<DeskEvent> local) async {
    if (!shared || actor != owner) throw StateError('invalid');
    var added = 0;
    final area = org.collection(desk.name);
    for (final e in [...local]..sort((a, b) => a.rev.compareTo(b.rev))) {
      if (e.desk != desk || e.actor != 'device') throw StateError('invalid');
      final log = area.doc('log').collection('events').doc(e.id);
      final head = area.doc('current').collection('items').doc(e.key);
      final data = {
        ...e.data,
        'actor': owner,
        'originalAt': e.time.millisecondsSinceEpoch,
      }..remove('at');
      final created = await _commit((tx) async {
        final existing = (await tx.get(log)).data()?..remove('at');
        if (existing != null) {
          if (!mapEquals(existing, data)) throw StateError('stale');
          return false;
        }
        final old = (await tx.get(head)).data();
        if ((old?['id'] ?? '') != e.data['prior']) throw StateError('stale');
        final next = {...data, 'at': FieldValue.serverTimestamp()};
        tx.set(head, next);
        tx.set(log, next);
        return true;
      });
      if (created) added++;
    }
    return added;
  }
}

/// Ignore exact restores. Reject reused IDs with changed data before writing.
DeskBook pendingRegisterEvents(DeskBook device, DeskBook shared, String owner) {
  final uploaded = {for (final e in shared.events) e.id: e};
  final pending = <String, DeskEvent>{};
  for (final e in device.events) {
    final saved = uploaded[e.id];
    if (saved != null) {
      final fields = {...saved.data}
        ..remove('at')
        ..remove('originalAt')
        ..remove('actor');
      final local = {...e.data}
        ..remove('at')
        ..remove('actor');
      if (saved.data['originalAt'] != e.data['at'] ||
          saved.actor != owner ||
          !mapEquals(fields, local)) {
        throw StateError('stale');
      }
    } else {
      if (pending.containsKey(e.id) &&
          !mapEquals(e.data, pending[e.id]!.data)) {
        throw StateError('stale');
      }
      pending[e.id] = e;
    }
  }
  return DeskBook(pending.values.toList());
}
