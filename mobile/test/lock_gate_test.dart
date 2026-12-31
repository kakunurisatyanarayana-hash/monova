import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/app_lock.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/lock/lock_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LockController extends AppLockController {
  @override
  AppLockState build() => const AppLockState(status: LockStatus.checking);

  void show(LockStatus status) => state = AppLockState(status: status);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (_) async => null,
        );
  });

  for (final brightness in Brightness.values) {
    testWidgets('checking and locking hide protected content in $brightness', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(480, 960);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      final controller = _LockController();
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var presses = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appLockProvider.overrideWith(() => controller)],
          child: MaterialApp(
            theme: MonovaTheme.build(brightness),
            home: LockGate(
              child: Scaffold(
                body: Center(
                  child: ElevatedButton(
                    focusNode: focus,
                    onPressed: () => presses++,
                    child: const Text('Private customer balance'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final privateText = find.text('Private customer balance');
      final mountedButton = tester.element(
        find.byType(ElevatedButton, skipOffstage: false),
      );
      void expectHidden() {
        expect(privateText.hitTestable(), findsNothing);
        expect(find.bySemanticsLabel('Private customer balance'), findsNothing);
        expect(focus.canRequestFocus, isFalse);
      }

      expectHidden();
      final expectedColors = brightness == Brightness.dark
          ? MonovaColors.dark
          : MonovaColors.light;
      void expectThemeBackground() {
        final background = tester.widget<DecoratedBox>(
          find.byKey(const ValueKey('lock-theme-background')),
        );
        final gradient = (background.decoration as BoxDecoration).gradient!;
        expect(gradient.colors, [
          Color.alphaBlend(expectedColors.glowA, expectedColors.base),
          expectedColors.base,
          Color.alphaBlend(expectedColors.glowB, expectedColors.base),
        ]);
        expect(gradient.colors.every((color) => color.a == 1), isTrue);
      }

      expectThemeBackground();
      controller.show(LockStatus.locked);
      await tester.pump();
      await tester.pump();
      expectHidden();
      final lockScaffold = tester.widget<Scaffold>(
        find.descendant(
          of: find.byType(LockScreen),
          matching: find.byType(Scaffold),
        ),
      );
      expect(lockScaffold.backgroundColor!.a, 1);
      expectThemeBackground();

      controller.show(LockStatus.unlocked);
      await tester.pump();
      expect(privateText.hitTestable(), findsOneWidget);
      expect(tester.element(find.byType(ElevatedButton)), same(mountedButton));
      await tester.tap(privateText);
      await tester.pump();
      expect(presses, 1);
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isTrue);

      // A quick Home/reopen can go inactive -> resumed without hidden/paused.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      await tester.pump();
      expectHidden();
      expect(focus.hasFocus, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expectHidden();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(presses, 1);

      controller.show(LockStatus.unlocked);
      await tester.pump();
      expect(tester.element(find.byType(ElevatedButton)), same(mountedButton));
      expect(privateText.hitTestable(), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expectHidden();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expectHidden();
      await tester.pumpWidget(const SizedBox.shrink());
      semantics.dispose();
    });
  }
}
