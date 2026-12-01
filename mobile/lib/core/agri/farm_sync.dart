import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../../data/db/outbox_repository.dart' show newEventId;
import '../sync/sync_config.dart' show syncEnabled;
import '../sync/sync_transport.dart';
import 'agri_store.dart';

/// Farm records that go to the server once the owner is signed in. Offline builds never queue anything.
///
/// Each farm item (a customer, field, crop period, person, group, labour job or bin item) is one record.
/// Its key is "kind:id". The phone keeps:
///  - an outbox of changes not yet confirmed by the server (kept after a restart, sent when online);
///  - the server version of each record it last saw (the base version for the next change);
///  - conflicts: a change refused because another phone changed the record first. They wait for the owner.
///  - rejected: changes the server would not accept, with the reason.
/// A pulled change never overwrites a record that still has an unsent change or a conflict on this phone.

/// Storage key -> record kind.
const farmKindForKey = {
  'monova.farm.customers': 'customer',
  'monova.farm.fields': 'field',
  'monova.farm.periods': 'period',
  'monova.farm.employees': 'employee',
  'monova.farm.groups': 'group',
  'monova.farm.labourjobs': 'labour_job',
  'monova.farm.trash': 'bin',
};

/// Tests can switch sync on or off without a server address.
bool? farmSyncOverride;

/// The same storage the farm uses (secure storage on phones, browser storage on the web), unless a test replaces it.
AgriStorage defaultFarmStorage() => AgriStore.testStorage ?? (kIsWeb ? PrefsAgriStorage() : SecureAgriStorage());

bool get farmSyncEnabled => farmSyncOverride ?? syncEnabled;

/// One record that changed on this phone. [record] is null when it was deleted.
class FarmChange {
  const FarmChange({required this.kind, required this.id, this.record});
  final String kind;
  final String id;
  final Map<String, dynamic>? record;

  String get key => '$kind:$id';
  bool get deleted => record == null;
}

String _idOf(Map<String, dynamic> m) => '${m['id']}';

/// The changes between two saved lists of one kind of record: new or edited items, and items that are gone.
List<FarmChange> diffFarmRecords(String kind, List<Map<String, dynamic>> before, List<Map<String, dynamic>> after) {
  final beforeById = {for (final m in before) _idOf(m): m};
  final afterIds = {for (final m in after) _idOf(m)};
  return [
    for (final m in after)
      if (!beforeById.containsKey(_idOf(m)) || jsonEncode(beforeById[_idOf(m)]) != jsonEncode(m)) FarmChange(kind: kind, id: _idOf(m), record: m),
    for (final m in before)
      if (!afterIds.contains(_idOf(m))) FarmChange(kind: kind, id: _idOf(m)),
  ];
}

/// The farm sync state on this phone: outbox, versions, conflicts and rejected changes. Kept in the same storage as the farm.
class FarmSyncState {
  FarmSyncState(this.storage);

  final AgriStorage storage;

  static const _outboxKey = 'monova.farm.sync.outbox';
  static const _versionsKey = 'monova.farm.sync.versions';
  static const _conflictsKey = 'monova.farm.sync.conflicts';
  static const _rejectedKey = 'monova.farm.sync.rejected';
  static const _cursorKey = 'monova.farm.sync.cursor';

  Future<List<Map<String, dynamic>>> _list(String key) async {
    final raw = await storage.read(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      return [for (final m in jsonDecode(raw) as List<dynamic>) Map<String, dynamic>.from(m as Map)];
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveList(String key, List<Map<String, dynamic>> v) => storage.write(key, jsonEncode(v));

  Future<Map<String, int>> versions() async {
    final raw = await storage.read(_versionsKey);
    if (raw == null || raw.isEmpty) return {};
    return {for (final e in (jsonDecode(raw) as Map).entries) '${e.key}': (e.value as num).toInt()};
  }

  Future<void> _saveVersions(Map<String, int> v) => storage.write(_versionsKey, jsonEncode(v));

  Future<int> cursor() async => int.tryParse(await storage.read(_cursorKey) ?? '') ?? 0;
  Future<void> setCursor(int v) => storage.write(_cursorKey, '$v');

  Future<List<Map<String, dynamic>>> outbox() => _list(_outboxKey);
  Future<List<Map<String, dynamic>>> conflicts() => _list(_conflictsKey);
  Future<List<Map<String, dynamic>>> rejected() => _list(_rejectedKey);

  /// True while a change for this record waits in the outbox or in conflicts. Pulled changes are not applied then.
  Future<bool> hasPending(String key) async {
    final out = await outbox();
    final con = await conflicts();
    return out.any((e) => e['key'] == key) || con.any((e) => e['key'] == key);
  }

  /// Adds changes to the outbox. A newer change for a record replaces the older unsent one, but keeps its base version.
  Future<void> enqueue(Iterable<FarmChange> changes) async {
    final out = await outbox();
    final vs = await versions();
    for (final c in changes) {
      final i = out.indexWhere((e) => e['key'] == c.key);
      final base = i >= 0 ? (out[i]['baseVersion'] as num).toInt() : (vs[c.key] ?? 0);
      final event = {
        'eventId': newEventId(),
        'key': c.key,
        'kind': c.kind,
        'id': c.id,
        'baseVersion': base,
        'deleted': c.deleted,
        'record': c.record,
      };
      if (i >= 0) {
        out[i] = event;
      } else {
        out.add(event);
      }
    }
    await _saveList(_outboxKey, out);
  }

  /// Keeps the owner's own version of a conflicting record and sends it again, based on the server's version.
  Future<void> keepMine(String key) async {
    final con = await conflicts();
    final i = con.indexWhere((e) => e['key'] == key);
    if (i < 0) return;
    final c = con.removeAt(i);
    await _saveList(_conflictsKey, con);
    final out = await outbox();
    out.add({
      'eventId': newEventId(),
      'key': c['key'],
      'kind': c['kind'],
      'id': c['id'],
      'baseVersion': c['serverVersion'],
      'deleted': c['deleted'],
      'record': c['record'],
    });
    await _saveList(_outboxKey, out);
  }

  /// Drops the owner's own version and takes the server's version: the cursor is reset so the next pull brings it back.
  Future<void> useTheirs(String key) async {
    final con = await conflicts();
    con.removeWhere((e) => e['key'] == key);
    await _saveList(_conflictsKey, con);
    await setCursor(0);
  }

  /// Writes one pulled change into the saved farm list for its kind, without queueing it again.
  Future<void> applyRemote(FarmChange c) async {
    final storageKey = farmKindForKey.entries.firstWhere((e) => e.value == c.kind).key;
    final raw = await storage.read(storageKey);
    final items = raw == null || raw.isEmpty ? <Map<String, dynamic>>[] : [for (final m in jsonDecode(raw) as List<dynamic>) Map<String, dynamic>.from(m as Map)];
    items.removeWhere((m) => _idOf(m) == c.id);
    if (c.record != null) items.add(c.record!);
    await storage.write(storageKey, jsonEncode(items));
  }

  Future<void> rememberVersion(String key, int version) async {
    final vs = await versions();
    vs[key] = version;
    await _saveVersions(vs);
  }

  Future<void> addConflict(Map<String, dynamic> c) async {
    final con = await conflicts();
    con.removeWhere((e) => e['key'] == c['key']);
    con.add(c);
    await _saveList(_conflictsKey, con);
  }

  Future<void> addRejected(Map<String, dynamic> r) async {
    final rej = await rejected();
    rej.add(r);
    await _saveList(_rejectedKey, rej);
  }

  Future<void> clearRejected(String key) async {
    final rej = await rejected();
    rej.removeWhere((e) => e['key'] == key);
    await _saveList(_rejectedKey, rej);
  }

  Future<void> _removeFromOutbox(String eventId) async {
    final out = await outbox();
    out.removeWhere((e) => e['eventId'] == eventId);
    await _saveList(_outboxKey, out);
  }

  /// One run: send the outbox, then pull the server's farm changes. Throws [SyncOffline] or [SyncServerError].
  Future<FarmSyncReport> syncOnce(SyncTransport transport) async {
    var sent = 0, conflicts = 0, rejected = 0, pulled = 0;

    while (true) {
      final out = await outbox();
      if (out.isEmpty) break;
      final batch = out.take(200).toList();
      final response = await transport.postJson('/v1/sync/push', {
        'events': [
          for (final e in batch)
            {
              'eventId': e['eventId'],
              'entity': 'farm',
              'id': '00000000-0000-0000-0000-000000000000',
              'baseVersion': e['baseVersion'],
              'deleted': e['deleted'],
              'data': {'kind': e['kind'], 'key': e['key'], 'record': e['record'] ?? <String, dynamic>{}},
            },
        ],
      });
      final results = (response['results'] as List?) ?? const [];
      final answered = <String>{};
      for (final raw in results) {
        final r = Map<String, dynamic>.from(raw as Map);
        final eventId = '${r['eventId']}';
        final event = batch.where((e) => e['eventId'] == eventId).firstOrNull;
        if (event == null) continue;
        answered.add(eventId);
        final key = '${event['key']}';
        switch ('${r['status']}') {
          case 'applied':
            await rememberVersion(key, (r['version'] as num).toInt());
            await _removeFromOutbox(eventId);
            sent++;
            break;
          case 'duplicate':
            await _removeFromOutbox(eventId);
            sent++;
            break;
          case 'conflict':
            await addConflict({
              'key': key,
              'kind': event['kind'],
              'id': event['id'],
              'record': event['record'],
              'deleted': event['deleted'],
              'serverVersion': (r['serverVersion'] as num?)?.toInt() ?? 0,
              'message': '${r['message'] ?? 'Changed on another phone.'}',
            });
            await _removeFromOutbox(eventId);
            conflicts++;
            break;
          default:
            await addRejected({'key': key, 'message': '${r['message'] ?? 'The server did not accept this change.'}'});
            await _removeFromOutbox(eventId);
            rejected++;
            break;
        }
      }
      // An event the server did not answer stays in the outbox for the next run.
      if (answered.isEmpty) break;
    }

    var after = await cursor();
    while (true) {
      final response = await transport.getJson('/v1/sync/pull', {'after': '$after', 'limit': '200'});
      final changes = (response['changes'] as List?) ?? const [];
      if (changes.isEmpty) break;
      for (final raw in changes) {
        final ch = Map<String, dynamic>.from(raw as Map);
        if (ch['entity'] != 'farm') continue;
        final data = Map<String, dynamic>.from(ch['data'] as Map);
        final kind = '${data['kind']}';
        final key = '${data['key']}';
        if (!farmKindForKey.containsValue(kind) || await hasPending(key)) continue;
        final id = key.substring(kind.length + 1);
        final deleted = ch['deleted'] == true;
        final record = deleted ? null : Map<String, dynamic>.from(data['record'] as Map);
        await applyRemote(FarmChange(kind: kind, id: id, record: record));
        await rememberVersion(key, (ch['version'] as num).toInt());
        pulled++;
      }
      after = ((response['cursor'] as num?) ?? after).toInt();
      await setCursor(after);
    }
    return FarmSyncReport(sent: sent, conflicts: conflicts, rejected: rejected, pulled: pulled);
  }
}

/// What one farm sync run did.
class FarmSyncReport {
  const FarmSyncReport({this.sent = 0, this.conflicts = 0, this.rejected = 0, this.pulled = 0});
  final int sent;
  final int conflicts;
  final int rejected;
  final int pulled;
}
