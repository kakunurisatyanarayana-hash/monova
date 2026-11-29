import 'dart:async';

import '../../data/db/open_db.dart';
import '../../data/db/sync_client.dart';
import 'sync_transport.dart';

/// The sync server for this build, set with --dart-define=MONOVA_SYNC_URL=<address>. Empty means sync is off.
const syncServerUrl = String.fromEnvironment('MONOVA_SYNC_URL');

/// Development only: the owner id sent in the X-Dev-Owner header (--dart-define=MONOVA_DEV_OWNER=<id>).
/// The server accepts it only when it runs in Development mode. Release builds leave it empty.
const syncDevOwner = String.fromEnvironment('MONOVA_DEV_OWNER');

bool get syncEnabled => syncServerUrl.isNotEmpty;

/// Sends the queued changes and pulls the server's changes, then returns a short message for the screen.
Future<String> syncNow() async {
  if (!syncEnabled) return 'Sync is not set up in this build.';
  try {
    final client = SyncClient(
      db: openMonovaDatabase(),
      transport: DioSyncTransport(
        baseUrl: syncServerUrl,
        devOwner: syncDevOwner.isEmpty ? null : syncDevOwner,
      ),
      cursor: PrefsSyncCursor(),
    );
    final r = await client.syncOnce();
    final parts = <String>['Sent ${r.sent}', 'pulled ${r.pulled}'];
    if (r.conflicts > 0) parts.add('${r.conflicts} conflict(s) to review');
    if (r.rejected > 0) parts.add('${r.rejected} rejected');
    return parts.join(', ');
  } on SyncOffline catch (e) {
    return e.message;
  } on SyncServerError catch (e) {
    return e.toString();
  } catch (e) {
    return 'Sync failed: $e';
  }
}

Timer? _sendSoon;
Timer? _everyFewMinutes;

/// Called after every save. Sends the queue a few seconds later (so several quick edits go in one send), and checks
/// for changes from other devices every five minutes while the app is open. Nothing is pressed by the owner.
void scheduleSync() {
  if (!syncEnabled) return;
  _everyFewMinutes ??= Timer.periodic(const Duration(minutes: 5), (_) => syncNow());
  _sendSoon?.cancel();
  _sendSoon = Timer(const Duration(seconds: 3), () => syncNow());
}
