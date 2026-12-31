import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/business_profile.dart';
import 'package:monova_app/features/services/services_screen.dart';

ServiceSection _section(String name, List<String> routes) => ServiceSection(name, [
  for (final r in routes) ServiceItem(title: r, icon: Icons.circle, route: r),
]);

void main() {
  test('built modules have a route prefix and unbuilt ones do not', () {
    expect(AppModule.ledger.routePrefix, '/ledger');
    expect(AppModule.tools.routePrefix, '/tools');
    expect(AppModule.billing.routePrefix, '/billing');
    expect(AppModule.stock.routePrefix, isNull);
    expect(AppModule.tables.routePrefix, '/tables');
    expect(AppModule.fees.routePrefix, '/fees');
  });

  test('sections for the profile come first, in profile order', () {
    final sections = [
      _section('Calculators', ['/tools/emi']),
      _section('Property', ['/property']),
      _section('Ledger', ['/ledger']),
    ];
    final ordered = prioritizeSections(sections, ['/property', '/tools']);
    expect(ordered.map((s) => s.title), ['Property', 'Calculators', 'Ledger']);
  });

  test('without a profile the ledger and reminders stay first, as before', () {
    final sections = [
      _section('Calculators', ['/tools/emi']),
      _section('Reminders', ['/reminders']),
      _section('Ledger', ['/ledger']),
    ];
    final ordered = prioritizeSections(sections, const []);
    expect(ordered.map((s) => s.title), ['Ledger', 'Reminders', 'Calculators']);
  });

  test('a section is listed once even when several prefixes match it', () {
    final sections = [_section('Tools', ['/tools/emi', '/ledger'])];
    final ordered = prioritizeSections(sections, ['/tools', '/ledger']);
    expect(ordered, hasLength(1));
  });
}
