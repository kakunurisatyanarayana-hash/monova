import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:monova_app/core/activity_alerts.dart';
import 'package:monova_app/core/notification_store.dart';
import 'package:monova_app/core/property_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'account creation is recorded once while separate sign-ins remain separate',
    () async {
      await recordAccountAccess(accountId: 'account', created: true);
      await recordAccountAccess(accountId: 'account', created: true);
      await recordAccountAccess(
        accountId: 'account',
        at: DateTime(2026, 12, 14, 10),
      );
      await recordAccountAccess(
        accountId: 'account',
        at: DateTime(2026, 12, 14, 11),
      );
      final all = await NotificationStore.load();
      expect(all, hasLength(3));
      expect(all.map((a) => a.title), contains('MONOVA account created'));
      expect(all.every((a) => a.route == '/profile'), isTrue);
    },
  );
  test(
    'editing a resident does not generate a duplicate join notice',
    () async {
      final tenancy = Tenancy(
        id: 'tenancy',
        propertyId: 'property',
        roomId: 'room',
        bed: 1,
        personId: 'person',
        name: 'Test Resident',
        checkIn: DateTime(2026, 12, 14),
      );
      final book = PropertyBook(tenancies: [tenancy]);
      await PropertyStore.save(book);
      await PropertyStore.save(book);
      final all = await NotificationStore.load();
      expect(all, hasLength(1));
      expect(all.single.route, '/person/person');
      expect(all.single.title, 'Test Resident added');
    },
  );
}
