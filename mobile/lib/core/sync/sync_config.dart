import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import '../../data/db/open_db.dart';
import '../../data/db/sync_client.dart';
import '../agri/farm_sync.dart';
import 'sync_transport.dart';

/// The sync server for this build, set with --dart-define=MONOVA_SYNC_URL=<address>. Empty means sync is off.
const syncServerUrl = String.fromEnvironment('MONOVA_SYNC_URL');

/// Development only: the owner id sent in the X-Dev-Owner header (`--dart-define=MONOVA_DEV_OWNER=<id>`).
/// The server accepts it only when it runs in Development mode. Release builds leave it empty.
const syncDevOwner = String.fromEnvironment('MONOVA_DEV_OWNER');

bool get syncEnabled => syncServerUrl.isNotEmpty;

/// Sends the queued changes and pulls the server's changes, then returns a short message for the screen.
/// The signed-in owner's token for the server. Null when nobody is signed in.
Future<String?> _ownerToken() async {
  try {
    return await FirebaseAuth.instance.currentUser?.getIdToken();
  } catch (_) {
    return null;
  }
}

bool _signedIn() {
  try {
    return FirebaseAuth.instance.currentUser != null;
  } catch (_) {
    return false;
  }
}

Future<String>? _activeSync;

Future<String> syncNow() => _activeSync ??= _runSync().whenComplete(() {
  _activeSync = null;
});

Future<String> _runSync() async {
  if (!syncEnabled) return 'Sync is not set up in this build.';
  if (!_signedIn() && syncDevOwner.isEmpty) {
    return 'Sign in to save your records on the server. Until then they stay on this phone.';
  }
  try {
    final transport = DioSyncTransport(
      baseUrl: syncServerUrl,
      tokenProvider: _ownerToken,
      devOwner: syncDevOwner.isEmpty ? null : syncDevOwner,
    );
    final client = SyncClient(db: openMonovaDatabase(), transport: transport, cursor: PrefsSyncCursor());
    final r = await client.syncOnce();
    final farm = await FarmSyncState(defaultFarmStorage()).syncOnce(transport);
    final parts = <String>[
      'Sent ${r.sent + farm.sent}',
      'pulled ${r.pulled + farm.pulled}',
    ];
    final conflicts = r.conflicts + farm.conflicts;
    final rejected = r.rejected + farm.rejected;
    if (conflicts > 0) parts.add('$conflicts conflict(s) to review');
    if (rejected > 0) parts.add('$rejected rejected');
    return parts.join(', ');
  } on SyncOffline catch (e) {
    return e.message;
  } on SyncServerError catch (e) {
    return e.toString();
  } catch (e) {
    return 'Sync failed: $e';
  }
}

/// At app start: once Firebase has restored the signed-in account, send the queue and pull everything from the server.
/// This is what brings the records back after a phone reset and a sign-in. Does nothing without a server or sign-in.
Future<void> syncAtStart() async {
  if (!syncEnabled) return;
  try {
    _authChanges ??= FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user == null) {
        _sendSoon?.cancel();
        _everyFewMinutes?.cancel();
        _everyFewMinutes = null;
        return;
      }
      _startPeriodicSync();
      unawaited(_syncAfterSignIn());
    });
  } catch (_) {
    return;
  }
}

Future<void> _syncAfterSignIn() async {
  await _activeSync;
  await syncNow();
}

StreamSubscription<User?>? _authChanges;
Timer? _sendSoon;
Timer? _everyFewMinutes;

void _startPeriodicSync() {
  _everyFewMinutes ??= Timer.periodic(const Duration(minutes: 5), (_) => syncNow());
}

/// Called after every save. Sends the queue a few seconds later (so several quick edits go in one send), and checks
/// for changes from other devices every five minutes while the app is open. Nothing is pressed by the owner.
void scheduleSync() {
  if (!syncEnabled || (!_signedIn() && syncDevOwner.isEmpty)) return;
  _startPeriodicSync();
  _sendSoon?.cancel();
  _sendSoon = Timer(const Duration(seconds: 3), () => syncNow());
}
