import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/business_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('every profile lists its modules most important first', () {
    expect(modulesFor(BusinessKind.shop), [AppModule.billing, AppModule.stock, AppModule.ledger, AppModule.tools]);
    expect(modulesFor(BusinessKind.restaurant), [AppModule.billing, AppModule.tables, AppModule.stock, AppModule.ledger, AppModule.tools]);
  });

  test('only built modules are visible, so unbuilt ones never appear', () {
    expect(visibleModulesFor(BusinessKind.shop), [AppModule.billing, AppModule.stock, AppModule.ledger, AppModule.tools]);
    expect(visibleModulesFor(BusinessKind.organisation), [AppModule.fees, AppModule.groups, AppModule.ledger, AppModule.vault, AppModule.tools]);
    for (final k in BusinessKind.values) {
      expect(visibleModulesFor(k).every((m) => m.built), isTrue);
    }
  });

  test('property owners see property first and keep farm records', () {
    expect(visibleModulesFor(BusinessKind.propertyOwner).first, AppModule.property);
    expect(visibleModulesFor(BusinessKind.propertyOwner), contains(AppModule.farm));
  });

  test('the saved profile is kept across loads and defaults to personal', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await BusinessProfileStore.load(), BusinessKind.personal);
    await BusinessProfileStore.save(BusinessKind.hotel);
    expect(await BusinessProfileStore.load(), BusinessKind.hotel);
  });

  test('an unknown saved value falls back to personal', () async {
    SharedPreferences.setMockInitialValues({'monova.business_kind': 'nonsense'});
    expect(await BusinessProfileStore.load(), BusinessKind.personal);
  });

  test('a profile is marked chosen only after the user picks one', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await BusinessProfileStore.isChosen(), isFalse);
    await BusinessProfileStore.save(BusinessKind.personal);
    expect(await BusinessProfileStore.isChosen(), isTrue);
  });
}
