// Standalone test target. Never imported by either release entry point.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:monova_app/core/cloud.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/cloud/owner_account_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (CloudConfig.projectId != 'demo-monova' || Uri.base.host != '127.0.0.1') {
    throw StateError('Run only on loopback with demo-monova');
  }
  await startCloud();
  if (!cloudReady) throw StateError('Test Firebase configuration missing');
  final auth = FirebaseAuth.instance;
  await auth.useAuthEmulator('127.0.0.1', 9099);
  await auth.authStateChanges().first;
  runApp(
    MaterialApp(
      theme: MonovaTheme.build(Brightness.light),
      home: const OwnerAccountScreen(),
    ),
  );
}
