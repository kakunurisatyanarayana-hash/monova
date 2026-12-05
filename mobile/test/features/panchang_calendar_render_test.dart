import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/tools/panchang_calendar_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renders the Hindu calendar at a phone width and a desktop width. It checks that nothing overflows or throws,
/// and that the tradition chips are on screen.
void main() {
  testWidgets(
    'calendar renders at phone and desktop widths without layout errors',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      try {
        for (final size in [const Size(390, 844), const Size(1100, 900)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          errors.clear();
          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                theme: MonovaTheme.build(Brightness.light),
                home: const PanchangCalendarScreen(),
              ),
            ),
          );
          // Festival data and the day calculation load asynchronously.
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(seconds: 3)),
          );
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump(const Duration(milliseconds: 300));

          for (final e in errors) {
            debugPrint('LAYOUT ERROR at $size:\n${e.toString()}');
          }
          expect(errors, isEmpty, reason: 'layout error at $size');
          expect(
            find.text('Hindu'),
            findsWidgets,
            reason: 'tradition chips missing at $size',
          );
          expect(
            find.text('Christian'),
            findsWidgets,
            reason: 'tradition chips missing at $size',
          );
          await tester.pumpWidget(const SizedBox());
        }
      } finally {
        FlutterError.onError = previous;
        tester.view.resetPhysicalSize();
      }
    },
  );
}
