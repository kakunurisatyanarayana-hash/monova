import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase settings are passed at build time, so nothing is written into the source code:
///   --dart-define=FIREBASE_PROJECT_ID=...  --dart-define=FIREBASE_SENDER_ID=...
///   --dart-define=FIREBASE_API_KEY=...     --dart-define=FIREBASE_WEB_APP_ID=...  (web)
///   --dart-define=FIREBASE_ANDROID_APP_ID=... (Android)
/// Without them the app stays fully offline and shows that cloud sync is not set up.
/// Online voice help (the cloud model that understands harder sentences). Off until the voice gateway is deployed
/// and MONOVA_VOICE_API_URL is set for the build. Set to true in code to show the switch and use it.
/// A plain variable only so the online-help tests can switch it on; the app never changes it.
bool kOnlineVoiceEnabled = false;

class CloudConfig {
  CloudConfig._();

  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const webAppId = String.fromEnvironment('FIREBASE_WEB_APP_ID');
  static const androidAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');

  static String get appId => kIsWeb ? webAppId : androidAppId;

  /// Where the web app (and so the complaint form) is published. Defaults to the Firebase Hosting address.
  static const hostingBase = String.fromEnvironment('PUBLIC_BASE_URL', defaultValue: 'https://monova-7516a.web.app');

  static bool get isSet => projectId.isNotEmpty && senderId.isNotEmpty && apiKey.isNotEmpty && appId.isNotEmpty;
}

/// True once Firebase has started. Every cloud feature checks this and keeps working offline when it is false.
bool cloudReady = false;

/// Starts Firebase when it is configured. Never throws: a failure leaves the app offline, with the reason in the log.
Future<void> startCloud() async {
  if (!CloudConfig.isSet) return;
  try {
    // Android already has a default app from google-services.json. The web
    // API key is different even when both apps belong to the same project.
    final nativeAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final app = nativeAndroid
        ? await Firebase.initializeApp()
        : await Firebase.initializeApp(
            options: FirebaseOptions(
              apiKey: CloudConfig.apiKey,
              appId: CloudConfig.appId,
              messagingSenderId: CloudConfig.senderId,
              projectId: CloudConfig.projectId,
              authDomain: CloudConfig.authDomain.isEmpty ? null : CloudConfig.authDomain,
            ),
          );
    if (app.options.projectId != CloudConfig.projectId ||
        app.options.appId != CloudConfig.appId) {
      throw StateError('Firebase app does not match this build');
    }
    cloudReady = true;
  } catch (e) {
    debugPrint('Cloud startup failed (${e.runtimeType}).');
  }
}
