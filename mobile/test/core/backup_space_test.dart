import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/backup_codec.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('restoring adds no space when nothing new is in the backup', () {
    const contents = BackupContents(records: {'notes': [{'id': 'a', 'text': 'hello'}]});
    expect(restoreGrowthChars(contents, contents), 0);
  });

  test('a restore that adds records reports the added characters', () {
    const current = BackupContents();
    final merged = BackupContents(records: {
      'notes': [
        {'id': 'a', 'text': 'x' * 1000},
      ],
    });
    expect(restoreGrowthChars(current, merged), greaterThanOrEqualTo(1000));
  });

  test('the space check passes when there is room, and leaves no probe key behind', () async {
    await checkBrowserSpace(10000);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('monova.restore.space-check'), isNull);
  });

  test('the space check does nothing when no space is needed', () async {
    await checkBrowserSpace(0);
  });
}
