import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/app_lock.dart';
import 'package:monova_app/core/bill_ocr_io.dart';
import 'package:monova_app/core/bill_scan_common.dart';
import 'package:monova_app/core/bill_text_parser.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const camera = MethodChannel('monova/bill_camera');
  const store = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  tearDown(() {
    messenger.setMockMethodCallHandler(camera, null);
    messenger.setMockMethodCallHandler(store, null);
  });
  test(
    'camera reads split totals in visual order and respects cancellation',
    () async {
      messenger.setMockMethodCallHandler(
        camera,
        (call) async =>
            '[["100.00",220,80,18],["TEST SHOP",0,0,20],["TOTAL Rs",0,80,18]]',
      );
      expect(parseBillText(await readBillFrame()).amountRupees, 100);
      messenger.setMockMethodCallHandler(camera, (_) async => null);
      await expectLater(
        readBillFrame(),
        throwsA(isA<PhotoSelectionCancelled>()),
      );
    },
  );
  test('failed PIN read blocks access until a successful retry', () async {
    final scope = ProviderContainer();
    addTearDown(scope.dispose);
    final calls = <String>[];
    messenger.setMockMethodCallHandler(store, (call) async {
      calls.add(call.method);
      throw PlatformException(code: 'decrypt');
    });
    scope.read(appLockProvider);
    await Future<void>.delayed(Duration.zero);
    expect(scope.read(appLockProvider).status, LockStatus.unavailable);
    expect(calls, ['read']);
    messenger.setMockMethodCallHandler(store, (_) async => 'present');
    scope.refresh(appLockProvider);
    await Future<void>.delayed(Duration.zero);
    expect(scope.read(appLockProvider).status, LockStatus.locked);
  });
}
