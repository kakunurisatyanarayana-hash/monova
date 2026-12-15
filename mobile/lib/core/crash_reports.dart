import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'dart:ui';

/// Crash reports go to Firebase Crashlytics on phones and tablets only.
/// Web builds and debug runs send nothing.
///
/// What is sent: the error, its stack trace, and the device model and system version.
/// What is never sent on purpose: saved records, amounts, names, PINs or backup contents.
/// Error messages come from the code, so keep user data out of exception text.
bool get crashReportsSupported =>
    !kIsWeb &&
    !kDebugMode &&
    (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

/// Starts recording crashes. Call only after Firebase has started. The app's own error handling still runs first.
void startCrashReports() {
  if (!crashReportsSupported) return;
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    previous?.call(details);
    FirebaseCrashlytics.instance.recordFlutterFatalError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };
}
