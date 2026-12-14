import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:monova_app/core/notification_store.dart';
import 'package:monova_app/core/notifications.dart';

AppNotification alert(String id) => AppNotification(
  id: id,
  kind: NotificationKind.system,
  title: 'Update $id',
  body: '',
  createdAt: DateTime(2026, 12, 14),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'simultaneous alerts retain every update and repeated IDs appear once',
    () async {
      await Future.wait([
        for (var i = 0; i < 20; i++) NotificationStore.add(alert('$i')),
        for (var i = 0; i < 20; i++) NotificationStore.add(alert('$i')),
      ]);
      final all = await NotificationStore.load();
      expect(all, hasLength(20));
      expect(all.map((n) => n.id).toSet(), hasLength(20));
    },
  );
  test(
    'editing an alert keeps incoming alerts saved at the same time',
    () async {
      await NotificationStore.add(alert('first'));
      await Future.wait([
        NotificationStore.add(alert('incoming')),
        NotificationStore.updateAll(
          (all) => updateNotification(
            all,
            'first',
            (n) => n.copyWith(readAt: DateTime(2026, 12, 14, 10)),
          ),
        ),
      ]);
      final all = await NotificationStore.load();
      expect(all, hasLength(2));
      expect(all.singleWhere((n) => n.id == 'first').isRead, isTrue);
      expect(all.singleWhere((n) => n.id == 'incoming').isRead, isFalse);
    },
  );
}
