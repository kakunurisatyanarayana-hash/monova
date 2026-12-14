import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/shell/main_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The phone header must fit at 390 px and show the calendar and clock buttons.
void main() {
  testWidgets('phone header fits at 390 px', (tester) async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        ShellRoute(
          builder: (context, state, child) => MainShell(child: child),
          routes: [
            GoRoute(path: '/home', builder: (_, __) => const SizedBox()),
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
      await tester.tap(find.byTooltip('Quick links'));
      await tester.pumpAndSettle();
      expect(find.text('Hindu calendar'), findsOneWidget);
      expect(find.text('World clocks'), findsOneWidget);
      expect(errors, isEmpty);
    } finally {
      FlutterError.onError = previous;
      tester.view.resetPhysicalSize();
    }
  });
}
