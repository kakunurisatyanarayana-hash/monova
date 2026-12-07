import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/auto_alerts.dart';
import 'core/voice/assistant_engine.dart';
import 'core/cloud.dart';
import 'core/cloud_sync.dart';
import 'core/morning_digest.dart';
import 'core/sync/sync_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Cloud sync is optional: if Firebase is not configured or cannot start, the app runs offline as before.
  await startCloud().timeout(const Duration(seconds: 4), onTimeout: () {});
  // Sync once at start, without waiting for a button press. It does nothing unless the owner is signed in.
  AutoSync.atStart();
  // Online builds: send the queue and pull the owner's records from the server once they are signed in.
  unawaited(syncAtStart());
  // Rent and EMI alerts are set up from the saved dates, with no manual step. Refreshed again on resume.
  unawaited(syncAutoAlerts());
  // The morning digest: seven days of greetings, festivals and dues, refreshed each time the app opens.
  unawaited(refreshMorningDigest());
  // The on-device voice assistant engine. Nothing is downloaded here; the model is installed from Settings.
  unawaited(initOnDeviceAssistant().catchError((_) {}));
  WidgetsBinding.instance.addObserver(_SyncOnResume());
  runApp(const ProviderScope(child: MonovaApp()));
}

/// Syncs again whenever the app comes back to the foreground. AutoSync limits how often this really runs.
class _SyncOnResume extends WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AutoSync.run();
      scheduleSync();
      unawaited(syncAutoAlerts());
      unawaited(refreshMorningDigest());
    }
  }
}
