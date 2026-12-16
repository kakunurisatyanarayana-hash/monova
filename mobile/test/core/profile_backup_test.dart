import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:monova_app/core/profile_store.dart';

void main() {
  test('a damaged main profile falls back to the backup copy', () async {
    SharedPreferences.setMockInitialValues({
      profileKey: 'not json',
      profileBackupKey: '[{"name":"Asha","phone":"","email":"","photo":""}]',
    });
    final p = await loadProfile();
    expect(p?.name, 'Asha');
  });

  test('saving writes both copies, so a reload finds the profile', () async {
    SharedPreferences.setMockInitialValues({});
    await saveProfile(const LocalProfile(name: 'Ravi'));
    expect((await loadProfile())?.name, 'Ravi');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(profileBackupKey), contains('Ravi'));
  });

  test('no saved profile is still null, so setup is shown', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await loadProfile(), isNull);
  });
}
