import '../local_store.dart';

/// Who is using this phone. Changes only which modules are shown first; no data is moved or removed.
/// See docs/BUSINESS_PROFILE_DESIGN.md.
enum BusinessKind { personal, propertyOwner, hotel, restaurant, shop, organisation }

/// A part of the app that a profile can show.
enum AppModule { ledger, loans, property, groups, farm, vault, tools, fees, billing, stock, tables }

extension AppModuleStatus on AppModule {
  /// True when the module has working screens. Unbuilt modules are never shown, whatever the profile.
  bool get built => switch (this) {
    AppModule.ledger || AppModule.loans || AppModule.property || AppModule.groups || AppModule.farm || AppModule.vault || AppModule.tools => true,
    AppModule.fees || AppModule.billing || AppModule.stock || AppModule.tables => false,
  };
}

/// Each profile's modules, most important first. Home and menus follow this order.
const Map<BusinessKind, List<AppModule>> _modulesByKind = {
  BusinessKind.personal: [AppModule.ledger, AppModule.loans, AppModule.groups, AppModule.farm, AppModule.vault, AppModule.tools],
  BusinessKind.propertyOwner: [AppModule.property, AppModule.ledger, AppModule.loans, AppModule.farm, AppModule.vault, AppModule.tools],
  BusinessKind.hotel: [AppModule.property, AppModule.ledger, AppModule.billing, AppModule.vault, AppModule.tools],
  BusinessKind.restaurant: [AppModule.billing, AppModule.tables, AppModule.stock, AppModule.ledger, AppModule.tools],
  BusinessKind.shop: [AppModule.billing, AppModule.stock, AppModule.ledger, AppModule.tools],
  BusinessKind.organisation: [AppModule.fees, AppModule.groups, AppModule.ledger, AppModule.vault, AppModule.tools],
};

/// All modules a profile lists, built or not, most important first.
List<AppModule> modulesFor(BusinessKind kind) => List.of(_modulesByKind[kind] ?? const <AppModule>[]);

/// The modules a profile shows now: listed by the profile, built, in priority order.
List<AppModule> visibleModulesFor(BusinessKind kind) => [for (final m in modulesFor(kind)) if (m.built) m];

class BusinessProfileStore {
  BusinessProfileStore._();

  static const _key = 'monova.business_kind';

  /// Personal until the user picks something else, so existing users see no change.
  static Future<BusinessKind> load() async {
    final store = await LocalStore.open();
    final saved = store.readText(_key);
    for (final k in BusinessKind.values) {
      if (k.name == saved) return k;
    }
    return BusinessKind.personal;
  }

  static Future<void> save(BusinessKind kind) async {
    final store = await LocalStore.open();
    await store.writeText(_key, kind.name);
  }
}
