import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/record_book.dart';
import 'core/auto_alerts.dart';
import 'core/data_revision.dart';
import 'core/automatic_backup.dart';
import 'core/voice/assistant_engine.dart';
import 'core/cloud.dart';
import 'core/cloud_status.dart';
import 'core/cloud_sync.dart';
import 'core/public_complaints.dart';
import 'core/morning_digest.dart';
import 'core/crash_reports.dart';
import 'core/sync/sync_config.dart';

/// True for the public complaint form and status page, opened from a link (web hash routes such as /#/track?t=...).
bool _isPublicPage() {
  final fragment = Uri.base.fragment;
  final path = Uri.base.path;
  return fragment.startsWith(complaintFormRoute) ||
      fragment.startsWith(trackRoute) ||
      path == complaintFormRoute ||
      path == trackRoute;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RecordBook.initialize();
  final container = ProviderContainer();
  // Cloud sync is optional and starts in the background, so the first screen is not held up by it.
  // If Firebase cannot start, the app runs offline as before.
  final cloud = startCloud().then((_) {
    container.read(cloudStatusProvider.notifier).markReady(cloudReady);
    // Crash reports start only once Firebase is running, on phones and tablets.
    if (cloudReady) startCrashReports();
    // Sync once at start, without waiting for a button press. It does nothing unless the owner is signed in.
    AutoSync.atStart();
    // Online builds: send the queue and pull the owner's records from the server once they are signed in.
    unawaited(syncAtStart());
    // Rent and EMI alerts are set up from the saved dates, with no manual step. Refreshed again on resume.
    unawaited(syncAutoAlerts());
  });
  // The public complaint form and status page read cloud state on their first frame, so they wait for it (4 seconds at most).
  if (_isPublicPage()) {
    await cloud.timeout(const Duration(seconds: 4), onTimeout: () {});
  }
  // The morning digest: seven days of greetings, festivals and dues, refreshed each time the app opens.
  unawaited(refreshMorningDigest());
  unawaited(AutomaticBackup.start().catchError((_) {}));
  // The on-device voice assistant engine. Nothing is downloaded here; the model is installed from Settings.
  unawaited(initOnDeviceAssistant().catchError((_) {}));
  final observer = _SyncOnResume();
  WidgetsBinding.instance.addObserver(observer);
  dataRevision.addListener(observer.refreshAlerts);
  runApp(
    UncontrolledProviderScope(container: container, child: const MonovaApp()),
  );
}

/// Syncs again whenever the app comes back to the foreground. AutoSync limits how often this really runs.
class _SyncOnResume extends WidgetsBindingObserver {
  Timer? _refresh;
  bool _refreshing = false;
  void refreshAlerts() {
    _refresh?.cancel();
    _refresh = Timer(const Duration(seconds: 1), () async {
      if (_refreshing) {
        refreshAlerts();
        return;
      }
      _refreshing = true;
      try {
        await syncAutoAlerts();
        await refreshMorningDigest();
      } catch (_) {
        /* Saving a record must not fail because an alert is unavailable. */
      } finally {
        _refreshing = false;
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Wait a moment so the lock screen is drawn before this background work starts on the UI thread.
      Timer(const Duration(seconds: 2), () {
        AutoSync.run();
        scheduleSync();
        refreshAlerts();
        unawaited(AutomaticBackup.run().catchError((_) {}));
      });
    }
  }
}
