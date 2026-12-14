import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum BiometricAvailability { ready, notEnrolled, unsupported, unavailable, web }

/// Face or fingerprint unlock for the app lock. The PIN stays the fallback: this only adds a faster way in.
/// Nothing here stores a biometric; the phone's own check decides, and the app only learns yes or no.
class BiometricLock {
  BiometricLock._();

  static const _key = 'monova.lock.biometric';
  static final _auth = LocalAuthentication();

  /// Hardware support alone does not mean a face or fingerprint is enrolled.
  static Future<BiometricAvailability> availability() async {
    if (kIsWeb) return BiometricAvailability.web;
    try {
      if (!await _auth.canCheckBiometrics)
        return BiometricAvailability.unsupported;
      final enrolled = await _auth.getAvailableBiometrics();
      return enrolled.isEmpty
          ? BiometricAvailability.notEnrolled
          : BiometricAvailability.ready;
    } catch (_) {
      return BiometricAvailability.unavailable;
    }
  }

  static Future<bool> available() async =>
      await availability() == BiometricAvailability.ready;

  static Future<bool> openSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await const MethodChannel('monova/device_settings')
              .invokeMethod<bool>('biometricEnrollment') ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isOn() async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? false;

  static Future<void> setOn(bool on) async =>
      (await SharedPreferences.getInstance()).setBool(_key, on);

  /// Asks the phone for a face or fingerprint check. Returns false when it is cancelled, fails, or is not set up.
  static Future<bool> authenticate({required String reason}) async {
    final session = _BiometricSession();
    WidgetsBinding.instance.addObserver(session);
    try {
      final verified = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
      );
      return verified && !session.leftApp;
    } catch (_) {
      return false;
    } finally {
      WidgetsBinding.instance.removeObserver(session);
    }
  }
}

class _BiometricSession extends WidgetsBindingObserver {
  bool leftApp = false;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached)
      leftApp = true;
  }
}
