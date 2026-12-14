import 'local_store.dart';
import 'notifications.dart';

/// Keeps the notification history on this phone.
class NotificationStore {
  NotificationStore._();

  static const _key = 'monova.notifications';
  static Future<void> _pending = Future<void>.value();

  static Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _pending.then((_) => action());
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  static Future<List<AppNotification>> load() async {
    final store = await LocalStore.open();
    return [for (final m in store.readList(_key)) ?AppNotification.fromJson(m)];
  }

  static Future<void> _write(List<AppNotification> list) async {
    final store = await LocalStore.open();
    await store.writeList(_key, [
      for (final n in trimNotifications(list)) n.toJson(),
    ]);
  }

  static Future<void> save(List<AppNotification> list) =>
      _serialize(() => _write(list));

  /// Apply edits to the latest saved history, so incoming alerts cannot be lost.
  static Future<List<AppNotification>> updateAll(
    List<AppNotification> Function(List<AppNotification>) change,
  ) => _serialize(() async {
    final next = change(await load());
    await _write(next);
    return next;
  });

  /// Adds one notification, keeping existing ones, and returns the updated list.
  static Future<List<AppNotification>> add(AppNotification n) =>
      updateAll((all) => addNotification(all, n));
}
