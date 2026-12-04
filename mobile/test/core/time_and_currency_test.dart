import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/currency_calc.dart';
import 'package:monova_app/core/time_calc.dart';

void main() {
  setUpAll(initTimeZones);

  group('time between two clocks', () {
    test('09:00 to 17:30 is 8 h 30 min', () {
      expect(minutesBetween(9 * 60, 17 * 60 + 30), 510);
      expect(formatMinutes(510), '8 h 30 min');
    });

    test('a time that ends the next day counts across midnight', () {
      expect(minutesBetween(22 * 60, 6 * 60), 480);
    });

    test('the same time is zero', () {
      expect(minutesBetween(600, 600), 0);
      expect(formatMinutes(0), '0 min');
    });
  });

  group('adding and subtracting a duration', () {
    test('09:00 plus 2 h 30 min is 11:30 on the same day', () {
      final r = shiftTime(9 * 60, 150);
      expect(clockText(r.minutes), '11:30');
      expect(r.days, 0);
    });

    test('23:30 plus 1 h is 00:30 on the next day', () {
      final r = shiftTime(23 * 60 + 30, 60);
      expect(clockText(r.minutes), '00:30');
      expect(dayShiftText(r.days), 'Next day');
    });

    test('00:30 minus 1 h is 23:30 on the previous day', () {
      final r = shiftTime(30, -60);
      expect(clockText(r.minutes), '23:30');
      expect(dayShiftText(r.days), 'Previous day');
    });
  });

  group('time zones from the bundled database', () {
    final day = DateTime(2026, 12, 4);

    test('10:00 in Kolkata is 04:30 UTC, the same day', () {
      final r = convertZone(10 * 60, 'Asia/Kolkata', 'Etc/UTC', day);
      expect(clockText(r.minutes), '04:30');
      expect(r.days, 0);
    });

    test('23:00 UTC is 04:30 in Kolkata, the next day', () {
      final r = convertZone(23 * 60, 'Etc/UTC', 'Asia/Kolkata', day);
      expect(clockText(r.minutes), '04:30');
      expect(dayShiftText(r.days), 'Next day');
    });

    test('daylight saving is applied: New York is UTC-4 in July and UTC-5 in January', () {
      final july = convertZone(12 * 60, 'America/New_York', 'Etc/UTC', DateTime(2026, 7, 1));
      final january = convertZone(12 * 60, 'America/New_York', 'Etc/UTC', DateTime(2026, 1, 15));
      expect(clockText(july.minutes), '16:00');
      expect(clockText(january.minutes), '17:00');
    });

    test('offset labels read as UTC+05:30 and UTC-05:00', () {
      expect(offsetLabelFor('Asia/Kolkata', day), 'UTC+05:30');
      expect(offsetLabelFor('America/New_York', DateTime(2026, 1, 15)), 'UTC-05:00');
    });

    test('the zone list has many zones, not a handful', () {
      final names = timeZoneNames();
      expect(names.length, greaterThan(300));
      expect(names, contains('Asia/Kolkata'));
      expect(names, contains('Asia/Dubai'));
    });

    test('a zone is labelled by city and region', () {
      expect(zoneLabel('Asia/Kolkata'), 'Kolkata (Asia)');
    });
  });

  group('currency conversion', () {
    test('USD to INR uses the rupee rate', () {
      expect(convertAmount(100, 'USD', 'INR', {'USD': 92.9891}), closeTo(9298.91, 0.001));
    });

    test('a cross rate goes through the rupee', () {
      // 1 AED is 92.9891 / 3.6725 rupees, so 100 AED is about 2,532.04 rupees.
      final rates = {'USD': 92.9891, 'AED': 92.9891 / 3.6725};
      expect(convertAmount(100, 'AED', 'INR', rates), closeTo(2532.04, 0.01));
    });

    test('a missing rate gives null, so the screen asks for it', () {
      expect(convertAmount(100, 'SAR', 'INR', {'USD': 92.9891}), isNull);
    });

    test('the same currency is unchanged', () {
      expect(convertAmount(42, 'INR', 'INR', {}), 42);
    });

    test('a typed rate overrides the online one', () {
      final merged = effectiveRupees({'SAR': 22.0, 'USD': 90.0}, {'SAR': 23.5});
      expect(merged['SAR'], 23.5);
      expect(merged['USD'], 90.0);
    });
  });

  group('online rate table', () {
    // The shape of https://open.er-api.com/v6/latest/USD, read on 2026-12-04 (rates trimmed).
    final table = <String, dynamic>{
      'result': 'success',
      'time_last_update_unix': 1796342552,
      'rates': {'USD': 1, 'INR': 92.9891, 'AED': 3.6725, 'EUR': 0.92, 'SAR': 3.75, 'BAD': 0},
    };

    test('rupees for every listed currency, worked out through the dollar', () {
      final r = rupeesFromRateTable(table);
      expect(r.date, '2026-12-04');
      expect(r.rupees['USD'], 92.9891);
      expect(r.rupees['AED'], closeTo(92.9891 / 3.6725, 0.0001));
      expect(r.rupees['EUR'], closeTo(92.9891 / 0.92, 0.0001));
      expect(r.rupees['SAR'], closeTo(92.9891 / 3.75, 0.0001));
    });

    test('a zero or missing rate is left out', () {
      expect(rupeesFromRateTable(table).rupees.containsKey('BAD'), isFalse);
    });

    test('a table without the rupee rate gives nothing', () {
      expect(rupeesFromRateTable({'rates': <String, dynamic>{}}).rupees, isEmpty);
    });

    test('the code list includes the named currencies and any online code', () {
      final codes = allCurrencyCodes(['XYZ']);
      expect(codes, contains('SAR'));
      expect(codes, contains('XYZ'));
      expect(codes, contains('INR'));
    });
  });
}
