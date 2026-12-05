import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/market/bullion_feed.dart';

void main() {
  // 2026-12-06 is a Sunday. The last weekday before it is Friday 2026-12-04.
  final sunday = DateTime(2026, 12, 6);

  test('no warning when the newest day is the last weekday', () {
    expect(sourceBehindMessage(latestDate: DateTime(2026, 12, 4), today: sunday), isNull);
  });

  test('warning when the newest day is two weekdays old', () {
    final note = sourceBehindMessage(latestDate: DateTime(2026, 12, 2), today: sunday);
    expect(note, contains('2026-12-02'));
  });

  test('a Monday uses Friday as the last weekday, so Friday data is current', () {
    final monday = DateTime(2026, 12, 7);
    expect(sourceBehindMessage(latestDate: DateTime(2026, 12, 4), today: monday), isNull);
  });

  test('no note when there is no stored rate at all', () {
    expect(sourceBehindMessage(latestDate: null, today: sunday), isNull);
  });
}
