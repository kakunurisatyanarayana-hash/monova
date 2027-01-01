import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../entry_store.dart';
import '../fees/fee_store.dart';
import '../local_store.dart';
import '../property_store.dart';
import 'dining.dart';
import 'operations.dart';
import 'register_links.dart';

typedef ModuleRows = Map<String, List<RowData>>;
const tableNumbersKey = 'monova.dining.tables';

List<String> moduleKeys(Desk desk) => switch (desk) {
  Desk.stock => [purchasesKey],
  Desk.fees => [FeeStore.storageKey],
  Desk.tables => [diningKey, tableNumbersKey],
  Desk.rooms => [
    propertiesKey,
    roomsKey,
    tenanciesKey,
    personsKey,
    paymentsKey,
  ],
};

/// The native module and its register read the same revision. Never replay
/// totals into a second ledger, or use a name as a record identifier.
class ModuleVersion {
  ModuleVersion(this.desk, this.number, this.body);
  final Desk desk;
  final int number;
  final String body;
  ModuleRows unpack() {
    final raw = jsonDecode(body) as RowData;
    final rows = <String, List<RowData>>{};
    for (final key in moduleKeys(desk)) {
      final byId = <String, RowData>{};
      for (final row in (raw[key] as List).cast<RowData>()) {
        final id = row['id'];
        if (id is! String || id.isEmpty) throw StateError('identity');
        if (byId.containsKey(id) && jsonEncode(byId[id]) != jsonEncode(row)) {
          throw StateError('conflict');
        }
        byId[id] = row;
      }
      rows[key] = byId.values.toList();
    }
    if (rows.length != raw.length) throw StateError('scope');
    return rows;
  }

  Future<T> read<T>(Future<T> Function() action) =>
      LocalStore.scoped(unpack(), action);
  Future<List<SourceRow>> preview() => read(() => originals(desk));

  static Future<ModuleVersion> seed(
    Desk desk, {
    required bool includeDevice,
  }) async {
    final store = await LocalStore.open();
    final rows = {
      for (final key in moduleKeys(desk))
        key: includeDevice ? store.readList(key, strict: true) : <RowData>[],
    };
    return prepare(desk, 0, rows);
  }

  static Future<ModuleVersion> prepare(
    Desk desk,
    int version,
    ModuleRows rows,
  ) async {
    final data = ModuleVersion(desk, version, jsonEncode(rows));
    final next = ModuleVersion(desk, version, jsonEncode(data.unpack()));
    if (utf8.encode(next.body).length > 800000) throw StateError('limit');
    await next.preview();
    return next;
  }
}

class LiveModule {
  LiveModule(this.store) : uid = store.actor;
  final DeskStore store;
  final String uid;
  DocumentReference<RowData> get ref =>
      store.org.collection(store.desk.name).doc('live');
  Stream<String?> membership() => store.org
      .collection('members')
      .doc(uid)
      .snapshots(includeMetadataChanges: true)
      .where((d) => !d.metadata.isFromCache && !d.metadata.hasPendingWrites)
      .map((d) => memberRole(d.data(), store.desk))
      .distinct();

  static String? memberRole(RowData? grant, Desk desk) {
    if (grant == null || grant['live'] != true || grant['section'] != desk.name) {
      return null;
    }
    return switch (grant['role']) {
      'operator' => 'operator',
      'viewer' => 'viewer',
      _ => null,
    };
  }

  Stream<ModuleVersion?> watch() => ref
      .snapshots(includeMetadataChanges: true)
      .where((d) => !d.metadata.hasPendingWrites && !d.metadata.isFromCache)
      .map((d) {
        if (uid != FirebaseAuth.instance.currentUser?.uid) {
          throw StateError('account');
        }
        return d.exists
            ? ModuleVersion(store.desk, d.get('version'), d.get('body'))
            : null;
      });

  Future<T> edit<T>(ModuleVersion base, Future<T> Function() action) async {
    final rows = base.unpack();
    final result = await LocalStore.scoped(rows, action);
    final next = await ModuleVersion.prepare(base.desk, base.number, rows);
    if (next.body != base.body) await commit(next);
    return result;
  }

  Future<void> commit(ModuleVersion next) async {
    if (next.desk != store.desk) throw StateError('scope');
    final audit = ref.collection('changes').doc();
    await retryRegisterLink(() async {
      if (uid != FirebaseAuth.instance.currentUser?.uid) {
        throw StateError('account');
      }
      final applied = await store.db.runTransaction<bool>((tx) async {
        final prior = (await tx.get(ref)).data();
        if (prior?['op'] == audit.id) return true;
        if ((prior?['version'] ?? 0) != next.number) return false;
        final meta = {
          'version': next.number + 1,
          'actor': uid,
          'at': FieldValue.serverTimestamp(),
        };
        tx.set(ref, {...meta, 'op': audit.id, 'body': next.body});
        tx.set(audit, meta);
        return true;
      });
      if (!applied) throw StateError('stale');
    });
  }
}
