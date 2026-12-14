import 'i18n.dart';
import 'notification_store.dart';
import 'notifications.dart';

/// These are on-device activity notices, not messages sent to another person.
Future<void> recordAccountAccess({
  required String accountId,
  bool created = false,
  String route = '/profile',
  DateTime? at,
}) async {
  final time = at ?? DateTime.now();
  await _record(
    AppNotification(
      id: created
          ? 'account-created|$accountId'
          : 'account-signin|$accountId|${time.microsecondsSinceEpoch}',
      kind: NotificationKind.system,
      title: tr(created ? 'ux_account_created' : 'ux_account_signed_in'),
      body: '',
      createdAt: time,
      route: route,
    ),
  );
}

Future<void> recordPersonAdded({
  required String id,
  required String name,
  required String route,
}) => _record(
  AppNotification(
    id: 'person-added|$id',
    kind: NotificationKind.system,
    title: trf('ux_person_added', {'name': name}),
    body: '',
    createdAt: DateTime.now(),
    route: route,
  ),
);

Future<void> _record(AppNotification notification) async {
  try {
    await NotificationStore.add(notification);
  } catch (_) {
    // An unavailable notification history must not fail sign-in or a saved entry.
  }
}
