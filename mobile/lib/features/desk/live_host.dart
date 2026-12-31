import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/business/live_module.dart';
import '../../core/business/operations.dart';
import '../../core/i18n.dart';

/// Only the module routes use this binding. Jobs, backups and personal
/// dashboards never store team rows in personal preferences.
class TeamSession extends ChangeNotifier {
  TeamSession._();
  static final instance = TeamSession._();
  LiveModule? module;
  ModuleVersion? version;
  String? role;
  Object? error;
  StreamSubscription<ModuleVersion?>? _data;
  StreamSubscription<User?>? _account;
  int generation = 0;
  void leave() {
    generation++;
    _data?.cancel();
    _account?.cancel();
    module = null;
    version = null;
    role = null;
    error = null;
    notifyListeners();
  }

  void attach(LiveModule next, String access) {
    leave();
    final token = generation;
    module = next;
    role = access;
    _account = FirebaseAuth.instance.authStateChanges().listen((u) {
      if (token == generation && u?.uid != next.uid) leave();
    });
    _data = next.watch().listen(
      (value) {
        if (token != generation) return;
        if (value == null) {
          leave();
          return;
        }
        if (version != null && version!.number >= value.number) return;
        version = value;
        error = null;
        notifyListeners();
      },
      onError: (Object e) {
        if (token != generation) return;
        version = null;
        error = e;
        notifyListeners();
      },
    );
    notifyListeners();
  }
}

class _TeamFrame extends InheritedWidget {
  const _TeamFrame(
    this.module,
    this.version,
    this.writer, {
    required super.child,
  });
  final LiveModule module;
  final ModuleVersion version;
  final bool writer;
  @override
  bool updateShouldNotify(_TeamFrame old) =>
      version != old.version || writer != old.writer;
}

bool isLive(BuildContext context) =>
    context.getInheritedWidgetOfExactType<_TeamFrame>() != null;

Future<T> inModule<T>(
  BuildContext context,
  Future<T> Function() task, {
  bool write = false,
}) async {
  if (!context.mounted) throw StateError('stale');
  final frame = context.getInheritedWidgetOfExactType<_TeamFrame>();
  if (frame == null) return task();
  final session = TeamSession.instance;
  if (frame.module != session.module || frame.version != session.version) {
    throw StateError('stale');
  }
  if (!write) return frame.version.read(task);
  if (!frame.writer) throw StateError('viewer');
  try {
    return await frame.module.edit(frame.version, task);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            tr(
              e is StateError && e.message == 'limit'
                  ? 'trade_limit'
                  : 'bridge_retry',
            ),
          ),
        ),
      );
    }
    throw StateError('stale');
  }
}

/// A new server revision remounts the original module. Dialog callbacks from
/// the old revision cannot write a stale list back over another employee's edit.
class LiveHost extends StatelessWidget {
  const LiveHost(this.desk, this.child, {super.key});
  final Desk desk;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final session = TeamSession.instance;
    return ListenableBuilder(
      listenable: session,
      builder: (ctx, _) {
        final module = session.module;
        if (module == null || module.store.desk != desk) return child;
        final version = session.version;
        final writer = session.role != 'viewer';
        return Column(
          children: [
            Material(
              color: Theme.of(ctx).colorScheme.secondaryContainer,
              child: SafeArea(
                bottom: false,
                child: Row(
                  children: [
                    const SizedBox(width: 10),
                    const Icon(Icons.sync, size: 19),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "${tr('bridge_shared')} · ${tr('bridge_${session.role}')}",
                      ),
                    ),
                    TextButton(
                      onPressed: session.leave,
                      child: Text(tr('desk_local')),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: session.error != null
                  ? Center(child: Text(tr('bridge_retry')))
                  : version == null
                  ? const Center(child: CircularProgressIndicator())
                  : _TeamFrame(
                      module,
                      version,
                      writer,
                      child: KeyedSubtree(
                        key: ObjectKey(version),
                        child: child,
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}
