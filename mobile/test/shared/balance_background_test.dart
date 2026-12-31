import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/widgets.dart';

void main() {
  for (final theme in ['light', 'grey', 'dark']) {
    testWidgets('balance has a painted contrast background in $theme', (
      t,
    ) async {
      final key = GlobalKey();
      late Color ink;
      var taps = 0;
      await t.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(
            theme == 'dark' ? Brightness.dark : Brightness.light,
            grey: theme == 'grey',
          ),
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (ctx) {
                  final c = ctx.monova;
                  ink = c.onAccent;
                  return RepaintBoundary(
                    key: key,
                    child: SizedBox(
                      width: 300,
                      height: 150,
                      child: MonovaCard(
                        gradient: c.hero,
                        onTap: () => taps++,
                        child: Center(
                          child: Text('₹65.00', style: TextStyle(color: ink)),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final pixels = await t.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        return data!;
      });
      for (final x in [30, 150, 270]) {
        final i = (35 * 300 + x) * 4;
        expect(pixels!.getUint8(i + 3), 255);
        final bg = Color.fromARGB(
          255,
          pixels.getUint8(i),
          pixels.getUint8(i + 1),
          pixels.getUint8(i + 2),
        );
        final values = [ink.computeLuminance(), bg.computeLuminance()]..sort();
        expect(
          (values.last + 0.05) / (values.first + 0.05),
          greaterThanOrEqualTo(4.5),
        );
      }
      await t.tap(find.text('₹65.00'));
      expect(taps, 1);
    });
  }
}
