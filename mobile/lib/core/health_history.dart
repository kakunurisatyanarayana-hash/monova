import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const healthHistoryKey = 'monova.health.history';

/// One saved health check. Stored only on this phone. Nothing here is sent to any server.
class HealthEntry {
  const HealthEntry({
    required this.id,
    required this.savedAt,
    required this.age,
    required this.male,
    required this.heightCm,
    required this.weightKg,
    required this.activity,
    required this.bmi,
    this.waistCm,
    this.hipCm,
    this.fatigueScore,
  });

  final String id;
  final DateTime savedAt;
  final int age;
  final bool? male;
  final double heightCm;
  final double weightKg;
  final String activity; // the ActivityLevel name
  final double bmi;
  final double? waistCm;
  final double? hipCm;
  final int? fatigueScore;

  Map<String, dynamic> toJson() => {
        'id': id,
        'savedAt': savedAt.toUtc().toIso8601String(),
        'age': age,
        'male': male,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'activity': activity,
        'bmi': bmi,
        'waistCm': waistCm,
        'hipCm': hipCm,
        'fatigueScore': fatigueScore,
      };

  factory HealthEntry.fromJson(Map<String, dynamic> j) => HealthEntry(
        id: '${j['id']}',
        savedAt: DateTime.parse('${j['savedAt']}'),
        age: (j['age'] as num).toInt(),
        male: j['male'] as bool?,
        heightCm: (j['heightCm'] as num).toDouble(),
        weightKg: (j['weightKg'] as num).toDouble(),
        activity: '${j['activity']}',
        bmi: (j['bmi'] as num).toDouble(),
        waistCm: (j['waistCm'] as num?)?.toDouble(),
        hipCm: (j['hipCm'] as num?)?.toDouble(),
        fatigueScore: (j['fatigueScore'] as num?)?.toInt(),
      );
}

/// Where the history text is kept. Phones use the platform's secure storage (encrypted by the operating system),
/// the same as the vault. Web has no secure storage, so it uses the browser's local storage.
abstract class HealthStorage {
  Future<String?> read();
  Future<void> write(String value);
}

class SecureHealthStorage implements HealthStorage {
  static const _secure = FlutterSecureStorage();

  @override
  Future<String?> read() => _secure.read(key: healthHistoryKey);

  @override
  Future<void> write(String value) => _secure.write(key: healthHistoryKey, value: value);
}

class PrefsHealthStorage implements HealthStorage {
  @override
  Future<String?> read() async => (await SharedPreferences.getInstance()).getString(healthHistoryKey);

  @override
  Future<void> write(String value) async => (await SharedPreferences.getInstance()).setString(healthHistoryKey, value);
}

/// In-memory storage for tests.
class MemoryHealthStorage implements HealthStorage {
  String? _value;

  @override
  Future<String?> read() async => _value;

  @override
  Future<void> write(String value) async => _value = value;
}

/// Loads, adds, edits and deletes the saved checks. The list is kept newest first.
class HealthHistory {
  HealthHistory([HealthStorage? storage]) : _storage = storage;

  /// Tests set this so no real device storage is used.
  static HealthStorage? testStorage;

  final HealthStorage? _storage;

  HealthStorage get _store => _storage ?? testStorage ?? (kIsWeb ? PrefsHealthStorage() : SecureHealthStorage());

  Future<List<HealthEntry>> _read() async {
    final raw = await _store.read();
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = [for (final m in jsonDecode(raw) as List<dynamic>) HealthEntry.fromJson(Map<String, dynamic>.from(m as Map))];
      return list;
    } catch (_) {
      // A damaged record is ignored rather than crashing the health screen.
      return [];
    }
  }

  Future<void> _write(List<HealthEntry> entries) => _store.write(jsonEncode([for (final e in entries) e.toJson()]));

  Future<List<HealthEntry>> load() async {
    final list = await _read();
    list.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return list;
  }

  /// Adds a new check, or replaces the one with the same id (that is how an edit is saved).
  Future<void> save(HealthEntry entry) async {
    final current = await _read();
    await _write([for (final e in current) if (e.id != entry.id) e, entry]);
  }

  Future<void> delete(String id) async {
    final current = await _read();
    await _write([for (final e in current) if (e.id != id) e]);
  }
}

/// A short, honest message about progress between the first and latest weight.
/// Losing at least 0.5 kg is called progress; anything else is described neutrally.
String progressMessage(List<HealthEntry> entries) {
  if (entries.length < 2) return 'Save a few checks over the weeks to see your progress here.';
  final ordered = [...entries]..sort((a, b) => a.savedAt.compareTo(b.savedAt));
  final change = ordered.last.weightKg - ordered.first.weightKg;
  if (change <= -0.5) return 'Wonderful progress! Your consistency matters more than perfection.';
  if (change >= 0.5) return 'Your weight has gone up since your first check. That is normal over time. Look at habits, sleep and activity, and talk to a doctor if you are worried.';
  return 'Your weight has stayed steady. Steady is a good place to be while you build habits.';
}
