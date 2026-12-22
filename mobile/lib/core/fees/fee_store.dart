import '../local_store.dart';
import 'fee_plan.dart';

/// Saves fee plans on this device. Offline only: sharing and cloud sync come in a later phase.
class FeeStore {
  FeeStore._();

  static const storageKey = 'monova.fee_plans';

  static Future<List<FeePlan>> loadPlans() async {
    final store = await LocalStore.open();
    return [for (final m in store.readList(storageKey, strict: true)) FeePlan.fromJson(m)];
  }

  static Future<void> savePlans(List<FeePlan> plans) async {
    final store = await LocalStore.open();
    await store.writeList(storageKey, [for (final p in plans) p.toJson()]);
  }

  /// Loads one plan, applies [change], saves, and returns the updated plan.
  /// A rule error from [change] is thrown before anything is saved.
  static Future<FeePlan> update(String planId, FeePlan Function(FeePlan plan) change) async {
    final plans = await loadPlans();
    final index = plans.indexWhere((p) => p.id == planId);
    if (index < 0) throw StateError('This fee plan was not found.');
    final updated = change(plans[index]);
    plans[index] = updated;
    await savePlans(plans);
    return updated;
  }

  /// A new id that is unlikely to clash on this device. Callers can pass their own in tests.
  static String newId(String prefix) => '$prefix-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
}
