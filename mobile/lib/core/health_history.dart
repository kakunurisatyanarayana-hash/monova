import 'local_store.dart';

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

  HealthEntry copyWith({DateTime? savedAt, int? age, bool? male, double? heightCm, double? weightKg, String? activity, double? bmi, double? waistCm, double? hipCm, int? fatigueScore}) =>
      HealthEntry(
        id: id,
        savedAt: savedAt ?? this.savedAt,
        age: age ?? this.age,
        male: male ?? this.male,
        heightCm: heightCm ?? this.heightCm,
        weightKg: weightKg ?? this.weightKg,
        activity: activity ?? this.activity,
        bmi: bmi ?? this.bmi,
        waistCm: waistCm ?? this.waistCm,
        hipCm: hipCm ?? this.hipCm,
        fatigueScore: fatigueScore ?? this.fatigueScore,
      );
}

/// Loads, adds, edits and deletes the saved checks. The list is kept newest first.
class HealthHistory {
  HealthHistory([LocalStore? store]) : _store = store;

  final LocalStore? _store;

  Future<LocalStore> get _open async => _store ?? await LocalStore.open();

  Future<List<HealthEntry>> load() async {
    final store = await _open;
    final list = [for (final m in store.readList(healthHistoryKey)) HealthEntry.fromJson(m)];
    list.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return list;
  }

  /// Adds a new check, or replaces the one with the same id (that is how an edit is saved).
  Future<void> save(HealthEntry entry) async {
    final store = await _open;
    final current = [for (final m in store.readList(healthHistoryKey)) HealthEntry.fromJson(m)];
    final next = [for (final e in current) if (e.id != entry.id) e, entry];
    await store.writeList(healthHistoryKey, [for (final e in next) e.toJson()]);
  }

  Future<void> delete(String id) async {
    final store = await _open;
    final current = [for (final m in store.readList(healthHistoryKey)) HealthEntry.fromJson(m)];
    await store.writeList(healthHistoryKey, [for (final e in current) if (e.id != id) e.toJson()]);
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
