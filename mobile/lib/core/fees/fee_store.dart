import '../local_store.dart';
import 'fee_plan.dart';

/// Saves fee plans on this device. Offline only: sharing and cloud sync come in a later phase.
class FeeStore {
  FeeStore._();

  static const _key = 'monova.fee_plans';

  static Future<List<FeePlan>> loadPlans() async {
    final store = await LocalStore.open();
    return [for (final m in store.readList(_key)) FeePlan.fromJson(m)];
  }

  static Future<void> savePlans(List<FeePlan> plans) async {
    final store = await LocalStore.open();
    await store.writeList(_key, [for (final p in plans) p.toJson()]);
  }

  /// A new id that is unlikely to clash on this device. Callers can pass their own in tests.
  static String newId(String prefix) => '$prefix-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
}
