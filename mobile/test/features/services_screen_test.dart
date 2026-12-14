import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/services/services_screen.dart';

void main() {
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
