import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/shell/main_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The phone header must fit at 390 px and show the calendar and clock buttons.
void main() {
  for (final width in [320.0, 390.0]) {
    testWidgets('calendar and clocks stay visible and fit at $width px', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (call) async => null,
          );
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          ShellRoute(
            builder: (context, state, child) => MainShell(child: child),
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const SizedBox()),
              GoRoute(
                path: '/tools/calendar',
                builder: (_, _) => const Text('Calendar page'),
              ),
              GoRoute(
                path: '/tools/clocks',
                builder: (_, _) => const Text('Clocks page'),
              ),
            ],
          ),
        ],
      );
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      try {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp.router(
              theme: MonovaTheme.build(Brightness.light),
              routerConfig: router,
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 1)),
        );
        await tester.pump(const Duration(milliseconds: 300));
        for (final e in errors) {
          debugPrint('SHELL ERROR:\n${e.toString()}');
        }
        expect(find.byTooltip('Hindu calendar'), findsOneWidget);
        expect(find.byTooltip('World clocks'), findsOneWidget);
        await tester.tap(find.byTooltip('Hindu calendar'));
        await tester.pumpAndSettle();
        expect(find.text('Calendar page'), findsOneWidget);
        router.go('/home');
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('World clocks'));
        await tester.pumpAndSettle();
        expect(find.text('Clocks page'), findsOneWidget);
        expect(errors, isEmpty);
      } finally {
        FlutterError.onError = previous;
        tester.view.resetPhysicalSize();
      }
    });
  }
}
