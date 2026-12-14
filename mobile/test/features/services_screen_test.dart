import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/services/services_screen.dart';

void main() {
  testWidgets(
    'services fit large text on a small phone and keep search usable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: const ServicesScreen(),
        ),
      );
      await tester.enterText(find.byType(TextField), 'calendar');
      await tester.pump();
      expect(find.text('Hindu calendar'), findsOneWidget);
      final section = allServiceSections.firstWhere(
        (s) => s.items.any((i) => i.route == '/tools/calendar'),
      );
      expect(find.text(section.subtitle!), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
  for (final width in [360.0, 1000.0]) {
    testWidgets('services are visible without opening groups at $width px', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: const ServicesScreen(),
        ),
      );
      expect(find.byType(ExpansionTile), findsNothing);
      expect(find.text('Customers & suppliers'), findsOneWidget);
      final field = find.byType(TextField);
      await tester.enterText(field, 'calendar');
      await tester.pump();
      expect(find.text('Hindu calendar'), findsOneWidget);
      expect(find.text('Customers & suppliers'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
