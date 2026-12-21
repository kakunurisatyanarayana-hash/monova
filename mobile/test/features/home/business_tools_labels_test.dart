import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/business_profile.dart';
import 'package:monova_app/features/home/business_tools_card.dart';

void main() {
  test('every visible module has a label and a route', () {
    for (final kind in BusinessKind.values) {
      for (final m in visibleModulesFor(kind)) {
        expect(businessModuleLabel(m), isNotEmpty, reason: m.name);
        expect(m.routePrefix, isNotNull, reason: m.name);
      }
    }
  });
}
