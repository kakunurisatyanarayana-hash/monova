import '../local_store.dart';
import '../record_book.dart';

/// Who is using this phone. Changes only which modules are shown first; no data is moved or removed.
/// See docs/BUSINESS_PROFILE_DESIGN.md.
enum BusinessKind { personal, propertyOwner, hotel, restaurant, shop, organisation }

/// A part of the app that a profile can show.
enum AppModule { ledger, loans, property, groups, farm, vault, tools, fees, billing, stock, tables }

extension AppModuleStatus on AppModule {
  /// True when the module has working screens. Unbuilt modules are never shown, whatever the profile.
  bool get built => switch (this) {
    AppModule.ledger || AppModule.loans || AppModule.property || AppModule.groups || AppModule.farm || AppModule.vault || AppModule.tools || AppModule.fees => true,
    AppModule.billing || AppModule.tables => true,
    AppModule.stock => true,
  };
}

extension AppModuleRoute on AppModule {
  /// Route prefix of the module's main screen, or null when it is not built.
  String? get routePrefix => switch (this) {
    AppModule.ledger => '/ledger',
    AppModule.loans => '/loans',
    AppModule.property => '/property',
    AppModule.groups => '/groups',
    AppModule.farm => '/farm',
    AppModule.vault => '/vault',
    AppModule.tools => '/tools',
    AppModule.fees => '/fees',
    AppModule.billing => '/billing',
    AppModule.tables => '/tables',
    AppModule.stock => '/register',
  };
}

/// Each profile's modules, most important first. Home and menus follow this order.
const Map<BusinessKind, List<AppModule>> _modulesByKind = {
  BusinessKind.personal: [AppModule.ledger, AppModule.loans, AppModule.groups, AppModule.farm, AppModule.vault, AppModule.tools],
  BusinessKind.propertyOwner: [AppModule.property, AppModule.ledger, AppModule.loans, AppModule.farm, AppModule.vault, AppModule.tools],
  BusinessKind.hotel: [AppModule.property, AppModule.ledger, AppModule.billing, AppModule.tables, AppModule.vault, AppModule.tools],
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

  static String get _key => RecordBook.current.key('monova.business_kind');

  /// Original installations keep their existing choice. Business setup asks for a profile.
  static Future<BusinessKind> load() async {
    final store = await LocalStore.open();
    final saved = store.readText(_key);
    for (final k in BusinessKind.values) {
      if (k.name == saved) return k;
    }
    return RecordBook.current == RecordBook.business ? BusinessKind.shop : BusinessKind.personal;
  }

  /// False until the user has picked a type, so Home can invite them to pick one.
  static Future<bool> isChosen() async {
    final store = await LocalStore.open();
    return store.readText(_key) != null;
  }

  static Future<void> save(BusinessKind kind) async {
    final store = await LocalStore.open();
    await store.writeText(_key, kind.name);
  }
}
