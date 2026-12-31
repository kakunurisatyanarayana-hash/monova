import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/ambient.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/cloud/owner_account_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final theme in ['dark', 'light', 'grey']) {
    testWidgets('OwnerAccountScreen has matching gutters in $theme', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: MonovaTheme.build(
              theme == 'dark' ? Brightness.dark : Brightness.light,
              grey: theme == 'grey',
            ),
            home: Builder(
              builder: (context) => RepaintBoundary(
                key: boundary,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AmbientBackground(colors: context.monova),
                    const OwnerAccountScreen(),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(Scaffold)).width, 760);
      final layer =
          boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await layer.toImage();
        try {
          final data = (await image.toByteData())!;
          int pixel(int x, int y) => data.getUint32((y * image.width + x) * 4);
          for (final y in [100, 400, 680]) {
            expect(pixel(30, y), pixel(1249, y));
            expect(pixel(259, y), pixel(260, y));
            expect(pixel(1019, y), pixel(1020, y));
          }
        } finally {
          image.dispose();
        }
      });
      expect(tester.takeException(), isNull);
    });
  }
}
