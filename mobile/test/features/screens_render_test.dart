import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/property_store.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/property/hostel_screens.dart';
import 'package:monova_app/features/property/property_person.dart';
import 'package:monova_app/features/property/property_screens.dart';
import 'package:monova_app/features/settings/settings_screen.dart';
import 'package:monova_app/features/tools/tools_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renders each screen at a phone size with some data, and fails on any layout error (overflow, exception).
/// This is the check that the pages build and fit on a phone. It does not judge the look.
Future<void> _render(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ProviderScope(
    child: MaterialApp(theme: MonovaTheme.build(Brightness.light), home: page),
  ));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _seed() async {
  await PropertyStore.save(PropertyBook(
    properties: [
      Property(id: 'p1', name: 'Sunrise Hostel', category: 'Hostel', address: 'Kothapalli, Nalgonda'),
    ],
    rooms: [
      Room(id: 'r1', propertyId: 'p1', number: '101', floor: 1, beds: 2, rentCents: 300000),
      Room(id: 'r2', propertyId: 'p1', number: '102', floor: 1, beds: 1, rentCents: 250000, maintenance: true),
      Room(id: 'r3', propertyId: 'p1', number: '201', floor: 2, beds: 3, rentCents: 400000),
    ],
    persons: [
      Person(id: 'x1', name: 'Ravi Kumar', createdAt: DateTime(2026, 11, 1), propertyId: 'p1', phone: '9848012345'),
    ],
    tenancies: [
      Tenancy(id: 't1', propertyId: 'p1', roomId: 'r1', bed: 1, name: 'Ravi Kumar', checkIn: DateTime(2026, 11, 1), personId: 'x1', rentCents: 300000),
    ],
  ));
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AgriStore.testStorage = MemoryAgriStorage();
    await _seed();
  });

  testWidgets('the properties list renders with the seeded hostel', (tester) async {
    await _render(tester, const PropertiesScreen());
    expect(tester.takeException(), isNull);
    expect(find.text('Sunrise Hostel'), findsOneWidget);
  });

  testWidgets('the property dashboard renders, and each of its four tabs renders', (tester) async {
    await _render(tester, const PropertyDashboardScreen(id: 'p1'));
    expect(tester.takeException(), isNull, reason: 'Rooms tab');
    for (final tab in ['People', 'Money', 'History', 'Rooms']) {
      final target = find.text(tab).first;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target.hitTestable());
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: '$tab tab');
    }
  });

  testWidgets('maintenance filters the room tiles and can be cleared', (tester) async {
    await _render(tester, const PropertyDashboardScreen(id: 'p1'));
    final maintenance = find.textContaining('Maintenance').first;
    await tester.ensureVisible(maintenance);
    await tester.pumpAndSettle();
    await tester.tap(maintenance.hitTestable());
    await tester.pumpAndSettle();
    expect(find.textContaining('102'), findsWidgets);
    expect(find.textContaining('101'), findsNothing);
    expect(find.textContaining('201'), findsNothing);
    await tester.tap(maintenance.hitTestable());
    await tester.pumpAndSettle();
    expect(find.textContaining('101'), findsWidgets);
    expect(find.textContaining('201'), findsWidgets);
  });

  testWidgets('a room opens from the dashboard and its detail renders', (tester) async {
    await _render(tester, const PropertyDashboardScreen(id: 'p1'));
    final room = find.textContaining('101').first;
    await tester.ensureVisible(room);
    await tester.pumpAndSettle();
    await tester.tap(room.hitTestable());
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(tester.takeException(), isNull, reason: 'room detail');
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('the hostel hub renders', (tester) async {
    await _render(tester, const HostelHubScreen(id: 'p1'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the complaints page renders', (tester) async {
    await _render(tester, const ComplaintsScreen(id: 'p1'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the person screen renders', (tester) async {
    await _render(tester, const PersonScreen(id: 'x1'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the settings screen renders', (tester) async {
    await _render(tester, const SettingsScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('the tools menu renders', (tester) async {
    await _render(tester, const ToolsScreen());
    expect(tester.takeException(), isNull);
  });
}
