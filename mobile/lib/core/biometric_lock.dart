import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Face or fingerprint unlock for the app lock. The PIN stays the fallback: this only adds a faster way in.
/// Nothing here stores a biometric; the phone's own check decides, and the app only learns yes or no.
class BiometricLock {
  BiometricLock._();

  static const _key = 'monova.lock.biometric';
  static final _auth = LocalAuthentication();

  /// True only on a phone where face or fingerprint is enrolled and usable. Always false on web and in tests.
  static Future<bool> available() async {
    if (kIsWeb) return false;
    try {
      return await _auth.canCheckBiometrics && await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isOn() async => (await SharedPreferences.getInstance()).getBool(_key) ?? false;

  static Future<void> setOn(bool on) async => (await SharedPreferences.getInstance()).setBool(_key, on);

  /// Asks the phone for a face or fingerprint check. Returns false when it is cancelled, fails, or is not set up.
  static Future<bool> authenticate({required String reason}) async {
    try {
      return await _auth.authenticate(localizedReason: reason, biometricOnly: true);
    } catch (_) {
      return false;
    }
  }
}
