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

  // Reapply only a single independent sale. A changed ticket, changed
  // table layout or a cancellation needs a human to review the new state.
  Future<ModuleVersion> mergeSale(
    ModuleVersion proposed,
    ModuleVersion current,
  ) async {
    if (desk != Desk.tables ||
        current.desk != desk ||
        proposed.desk != desk ||
        current.number <= number) {
      throw StateError('stale');
    }
    final before = unpack(),
        after = proposed.unpack(),
        latest = current.unpack();
    for (final rows in [after, latest]) {
      if (jsonEncode(before[tableNumbersKey]) !=
          jsonEncode(rows[tableNumbersKey])) {
        throw StateError('stale');
      }
    }
    Map<String, String> index(ModuleRows rows) => {
      for (final r in rows[diningKey]!) r['id'] as String: jsonEncode(r),
    };
    final old = index(before), next = index(after), live = index(latest);
    final changed = next.keys.where((id) => old[id] != next[id]).toList();
    if (changed.length != 1 || old.keys.any((id) => !next.containsKey(id))) {
      throw StateError('stale');
    }
    final id = changed.single;
    if (live[id] != old[id]) throw StateError('stale');
    final sale = Ticket.read(jsonDecode(next[id]!));
    if (sale.tender == Tender.credit) throw StateError('stale');
    await LocalStore.scoped(latest, () => DiningStore.save(sale));
    return prepare(desk, current.number, latest);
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
    if (grant == null ||
        grant['live'] != true ||
        grant['section'] != desk.name) {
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
    if (next.body != base.body) {
      try {
        await commit(next);
      } on StateError catch (e) {
        if (e.message != 'stale' || base.desk != Desk.tables) rethrow;
        final current = await watch().first.timeout(
          const Duration(seconds: 12),
        );
        if (current == null) rethrow;
        await commit(await base.mergeSale(next, current));
      }
    }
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
        if (next.desk == Desk.tables && prior != null) {
          final old = ModuleVersion(
            Desk.tables,
            next.number,
            prior['body'],
          ).unpack()[diningKey]!;
          final changed = {
            for (final row in next.unpack()[diningKey]!) row['id']: row,
          };
          for (final row in old) {
            final key = row['id'] as String;
            if (row['closed'] != null ||
                !RegExp(r'^sale-[0-9]{10,20}$').hasMatch(key) ||
                jsonEncode(row) == jsonEncode(changed[key])) {
              continue;
            }
            // Re-read the server-owned receipt in the same transaction that
            // closes a saved order, including after another cashier's edit.
            final state = (await tx.get(
              store.org.collection('qrRequests').doc(key),
            )).data();
            final bill = changed[key] == null
                ? null
                : Ticket.read(changed[key]!);
            if (state == null) {
              if (bill != null && bill.providerId.isNotEmpty) {
                throw StateError('payment');
              }
              continue;
            }
            if (state['state'] == 'review') {
              continue;
            }
            if (bill == null ||
                bill.open ||
                bill.tender != Tender.upi ||
                state['state'] != 'captured' ||
                bill.amounts.received != state['amount'] ||
                bill.paymentRef != state['rrn'] ||
                bill.providerId != state['payment'] ||
                bill.providerId.isEmpty) {
              throw StateError('payment');
            }
          }
        }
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
