import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/biometric_lock.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('face or fingerprint unlock is off until the person turns it on', () async {
    expect(await BiometricLock.isOn(), isFalse);
    await BiometricLock.setOn(true);
    expect(await BiometricLock.isOn(), isTrue);
    await BiometricLock.setOn(false);
    expect(await BiometricLock.isOn(), isFalse);
  });

  test('no biometric hardware is reported as unavailable, never as an error', () async {
    // Tests have no phone sensor, so the plugin is missing: the app must treat that as unavailable.
    expect(await BiometricLock.available(), isFalse);
  });

  test('a failed or missing check returns false, so the PIN stays the way in', () async {
    expect(await BiometricLock.authenticate(reason: 'test'), isFalse);
  });
}
