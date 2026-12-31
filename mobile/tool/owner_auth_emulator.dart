// Standalone test target. Never imported by either release entry point.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:monova_app/core/cloud.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/cloud/owner_account_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final android =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android && kDebugMode;
  if (CloudConfig.projectId != 'demo-monova' ||
      !(android || (kIsWeb && Uri.base.host == '127.0.0.1'))) {
    throw StateError('Run only on loopback with demo-monova');
  }
  if (android) {
    // Only use a separate debug package built without google-services.json.
    final app = await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: CloudConfig.apiKey,
        appId: CloudConfig.androidAppId,
        messagingSenderId: CloudConfig.senderId,
        projectId: CloudConfig.projectId,
      ),
    );
    if (app.options.projectId != 'demo-monova') {
      throw StateError('Unexpected project');
    }
  }
  await startCloud();
  if (!cloudReady) throw StateError('Test Firebase configuration missing');
  final auth = FirebaseAuth.instance;
  await auth.useAuthEmulator(android ? '10.0.2.2' : '127.0.0.1', 9099);
  // Let the screen handle restoration, including the first frame after restart.
  runApp(
    ProviderScope(
      child: MaterialApp(
        theme: MonovaTheme.build(Brightness.light),
        home: const OwnerAccountScreen(),
      ),
    ),
  );
}
