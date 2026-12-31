import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';
import 'package:monova_app/core/app_lock.dart';
import 'package:monova_app/core/biometric_lock.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/i18n_biometric.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/lock/lock_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends LocalAuthPlatform {
  bool hardware = true;
  List<BiometricType> enrolled = [];
  Completer<bool>? pending;
  int calls = 0;
  @override
  Future<bool> deviceSupportsBiometrics() async => hardware;
  @override
  Future<List<BiometricType>> getEnrolledBiometrics() async => enrolled;
  @override
  Future<bool> authenticate({
    required String localizedReason,
    required Iterable<AuthMessages> authMessages,
    AuthenticationOptions options = const AuthenticationOptions(),
  }) async {
    calls++;
    expect(options.biometricOnly, isTrue);
    return pending?.future ?? Future.value(false);
  }
}

class _Lock extends AppLockController {
  _Lock(this.initial);
  final LockStatus initial;
  @override
  AppLockState build() => AppLockState(status: initial);
  void show(LockStatus status) => state = AppLockState(status: status);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Auth auth;
  late LocalAuthPlatform previous;
  setUp(() {
    previous = LocalAuthPlatform.instance;
    auth = _Auth();
    LocalAuthPlatform.instance = auth;
    SharedPreferences.setMockInitialValues({});
    currentLang = AppLang.en;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (_) async => null,
        );
  });
  tearDown(() {
    LocalAuthPlatform.instance = previous;
  });
  test('hardware without enrollment differs from unsupported; face, weak and strong are usable', () async {
    expect(
      await BiometricLock.availability(),
      BiometricAvailability.notEnrolled,
    );
    for (final type in [
      BiometricType.face,
      BiometricType.fingerprint,
      BiometricType.weak,
      BiometricType.strong,
    ]) {
      auth.enrolled = [type];
      expect(await BiometricLock.available(), isTrue);
    }
    auth.hardware = false;
    expect(
      await BiometricLock.availability(),
      BiometricAvailability.unsupported,
    );
  });
  test('every new setup and recovery message exists in every language', () {
    for (final row in biometricStrings.values) {
      for (final lang in AppLang.values) {
        expect(row[lang], isNotEmpty);
      }
    }
  });
  Future<void> showTile(WidgetTester tester, _Lock lock) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appLockProvider.overrideWith(() => lock)],
        child: MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: const Scaffold(body: BiometricLockTile()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'biometric setting stays visible before PIN and explains missing enrollment',
    (tester) async {
      final lock = _Lock(LockStatus.disabled);
      await showTile(tester, lock);
      expect(find.text(tr('bio_unlock_title')), findsOneWidget);
      expect(find.text(tr('bio_pin_first')), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNull,
      );
      lock.show(LockStatus.unlocked);
      await tester.pumpAndSettle();
      expect(find.text(tr('bio_not_enrolled')), findsOneWidget);
      expect(find.text(tr('bio_setup')), findsOneWidget);
      auth.enrolled = [BiometricType.face];
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNotNull,
      );
      final pending = auth.pending = Completer<bool>();
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged!(
        true,
      );
      await tester.pump();
      expect(auth.calls, 1);
      expect(await BiometricLock.isOn(), isFalse);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNull,
      );
      pending.complete(true);
      await tester.pumpAndSettle();
      expect(await BiometricLock.isOn(), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'unsupported devices explain the fallback instead of hiding the setting',
    (tester) async {
      auth.hardware = false;
      await showTile(tester, _Lock(LockStatus.unlocked));
      expect(find.text(tr('bio_unsupported')), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNull,
      );
    },
  );
  testWidgets(
    'cancelled biometric keeps protected page hidden and keypad accessible on a small display',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      auth.enrolled = [BiometricType.fingerprint];
      await BiometricLock.setOn(true);
      final lock = _Lock(LockStatus.locked);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appLockProvider.overrideWith(() => lock)],
          child: MaterialApp(
            theme: MonovaTheme.build(Brightness.light),
            home: const LockGate(
              child: Scaffold(body: Text('Private customer data')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(auth.calls, 1);
      expect(lock.state.status, LockStatus.locked);
      expect(find.text('Private customer data'), findsNothing);
      // A cancelled automatic check stays quiet; the PIN is shown and the face or fingerprint button still works.
      expect(find.text(tr('bio_failed')), findsNothing);
      await tester.ensureVisible(find.text(tr('bio_unlock_button')));
      expect(find.text(tr('bio_unlock_button')).hitTestable(), findsOneWidget);
      await tester.tap(find.text(tr('bio_unlock_button')));
      await tester.pumpAndSettle();
      expect(auth.calls, 2);
      expect(find.text(tr('bio_failed')), findsOneWidget);
      expect(find.text('Private customer data'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('a late biometric success after leaving the app is rejected', (
    tester,
  ) async {
    auth.pending = Completer<bool>();
    final result = BiometricLock.authenticate(reason: 'test');
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    auth.pending!.complete(true);
    expect(await result, isFalse);
  });
  testWidgets(
    'successful biometric reveals the protected page only after confirmation',
    (tester) async {
      auth.enrolled = [BiometricType.face];
      auth.pending = Completer<bool>();
      await BiometricLock.setOn(true);
      final lock = _Lock(LockStatus.locked);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appLockProvider.overrideWith(() => lock)],
          child: MaterialApp(
            theme: MonovaTheme.build(Brightness.light),
            home: const LockGate(
              child: Scaffold(body: Text('Private customer data')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Private customer data'), findsNothing);
      expect(auth.calls, 1);
      auth.pending!.complete(true);
      await tester.pumpAndSettle();
      expect(find.text('Private customer data').hitTestable(), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.text('Private customer data'), findsNothing);
      // Do not leave the auto-prompt pending when disposing the test.
      auth.pending = null;
      await tester.pumpWidget(const SizedBox.shrink());
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    },
  );
  testWidgets('a successful system prompt waits for the activity to resume', (
    tester,
  ) async {
    auth.pending = Completer<bool>();
    final result = BiometricLock.authenticate(reason: 'test');
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    auth.pending!.complete(true);
    var finished = false;
    result.then((_) => finished = true);
    await tester.pump();
    expect(finished, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(await result, isTrue);
  });
}
