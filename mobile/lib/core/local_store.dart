import 'data_revision.dart';
import 'record_backup.dart' show bookKeys;
import 'record_book.dart';

import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Keeps small lists of records on the device (saved loan scenarios, calculator history).
/// Nothing is sent to a server. Data stays on this phone until the app data is cleared or the app is uninstalled.
class LocalStore {
  LocalStore(this._prefs) : _book = RecordBook.current;
  final RecordBook _book;

  final SharedPreferences _prefs;

  static final _scope = Object();
  static bool get inTeam => Zone.current[_scope] != null;
  static Future<T> scoped<T>(Map<String,List<Map<String,dynamic>>> rows, Future<T> Function() task) =>
    runZoned(task,zoneValues:{_scope:rows});
  static Future<LocalStore> open() async =>
      LocalStore(await SharedPreferences.getInstance());

  /// Decoded lists by key, reused while the saved text is unchanged. The dashboard reads the same lists from
  /// many cards at once; parsing each one only once per change keeps the first screen responsive.
  /// The text is compared on every read, so a save from any path (including direct writes) is always seen.
  static final Map<String, ({String raw, List<Map<String, dynamic>> items})> _decodedCache = {};

  List<Map<String, dynamic>> readList(String key, {bool strict = false, bool rawKey = false}) {
    final rows = Zone.current[_scope] as Map<String,List<Map<String,dynamic>>>?;
    if (rows!=null) return _copyList(rows[key]??(throw StateError('scope')));
    if (!rawKey && bookKeys.contains(key)) key = _book.key(key);
    final raw = _prefs.getString(key);
    if (raw == null) return [];
    final cached = _decodedCache[key];
    if (cached != null && cached.raw == raw) return _copyList(cached.items);
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final items = decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      _decodedCache[key] = (raw: raw, items: items);
      return _copyList(items);
    } catch (_) {
      if (strict) rethrow;
      // A damaged entry is ignored rather than crashing the calculator.
      return [];
    }
  }

  /// A deep copy, so callers that change what they read cannot change the cached copy.
  static List<Map<String, dynamic>> _copyList(List<Map<String, dynamic>> items) =>
      [for (final m in items) _copyValue(m) as Map<String, dynamic>];

  static Object? _copyValue(Object? v) {
    if (v is Map) return {for (final e in v.entries) e.key as String: _copyValue(e.value)};
    if (v is List) return [for (final e in v) _copyValue(e)];
    return v;
  }

  Future<void> writeList(String key, List<Map<String, dynamic>> items, {bool notify = true, bool rawKey = false}) async {
    final rows = Zone.current[_scope] as Map<String,List<Map<String,dynamic>>>?;
    if (rows!=null) {
      if(!rows.containsKey(key)) throw StateError('scope');
      rows[key]=_copyList(items);
      return;
    }
    if (!rawKey && bookKeys.contains(key)) key = _book.key(key);
    if (!await _prefs.setString(key, jsonEncode(items))) {
      throw StateError('Could not save $key');
    }
    if (notify) markDataChanged();
  }

  /// A device setting such as "read answers aloud". Not user data, so it does not mark data as changed.
  bool? readFlag(String key) => _prefs.getBool(key);

  Future<void> writeFlag(String key, bool value) => _prefs.setBool(key, value);

  /// A device-only cache (for example computed calendar months). Not user data, so it does not mark data as changed.
  String? readText(String key) => _prefs.getString(key);

  Future<void> writeText(String key, String value) =>
      _prefs.setString(key, value);
}
