import 'data_revision.dart';

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Keeps small lists of records on the device (saved loan scenarios, calculator history).
/// Nothing is sent to a server. Data stays on this phone until the app data is cleared or the app is uninstalled.
class LocalStore {
  LocalStore(this._prefs);

  final SharedPreferences _prefs;

  static Future<LocalStore> open() async =>
      LocalStore(await SharedPreferences.getInstance());

  List<Map<String, dynamic>> readList(String key, {bool strict = false}) {
    final raw = _prefs.getString(key);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      if (strict) rethrow;
      // A damaged entry is ignored rather than crashing the calculator.
      return [];
    }
  }

  Future<void> writeList(String key, List<Map<String, dynamic>> items) async {
    if (!await _prefs.setString(key, jsonEncode(items)))
      throw StateError('Could not save $key');
    markDataChanged();
  }

  /// A device setting such as "read answers aloud". Not user data, so it does not mark data as changed.
  bool? readFlag(String key) => _prefs.getBool(key);

  Future<void> writeFlag(String key, bool value) => _prefs.setBool(key, value);

  /// A device-only cache (for example computed calendar months). Not user data, so it does not mark data as changed.
  String? readText(String key) => _prefs.getString(key);

  Future<void> writeText(String key, String value) =>
      _prefs.setString(key, value);
}
