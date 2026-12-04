import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/currency_calc.dart';
import 'package:monova_app/core/time_calc.dart';

void main() {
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

  group('time zones', () {
    const ist = TimeZoneOption('India', 330);
    const utc = TimeZoneOption('UTC', 0);
    const ny = TimeZoneOption('New York', -300);

    test('10:00 in India is 04:30 UTC, the same day', () {
      final r = convertZone(10 * 60, ist, utc);
      expect(clockText(r.minutes), '04:30');
      expect(r.days, 0);
    });

    test('23:00 UTC is 04:30 in India, the next day', () {
      final r = convertZone(23 * 60, utc, ist);
      expect(clockText(r.minutes), '04:30');
      expect(dayShiftText(r.days), 'Next day');
    });

    test('offset labels read as UTC+05:30 and UTC-05:00', () {
      expect(ist.offsetLabel, 'UTC+05:30');
      expect(ny.offsetLabel, 'UTC-05:00');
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
  });

  group('online FX feed', () {
    // The shape of https://snapdata.dev/api/v1/fx/world/latest.json, read on 2026-12-05.
    final feed = <String, dynamic>{
      'observations': [
        {'date': '2026-12-02', 'instrument_id': 'EUR.USD.RATE', 'value': 1.0856},
        {'date': '2026-12-02', 'instrument_id': 'GBP.USD.RATE', 'value': 1.3019},
        {'date': '2026-12-02', 'instrument_id': 'USD.AED.RATE', 'value': 3.6725},
        {'date': '2026-12-02', 'instrument_id': 'USD.INR.RATE', 'value': 92.9891},
        {'date': '2026-12-02', 'instrument_id': 'USD.JPY.RATE', 'value': 161.3578},
        {'date': '2026-12-02', 'instrument_id': 'USD.SGD.RATE', 'value': 1.2947},
      ],
    };

    test('rupee rates for six currencies are worked out through the dollar', () {
      final r = rupeesFromFxFeed(feed);
      expect(r.date, '2026-12-02');
      expect(r.rupees['USD'], 92.9891);
      expect(r.rupees['EUR'], closeTo(1.0856 * 92.9891, 0.0001));
      expect(r.rupees['GBP'], closeTo(1.3019 * 92.9891, 0.0001));
      expect(r.rupees['AED'], closeTo(92.9891 / 3.6725, 0.0001));
      expect(r.rupees['JPY'], closeTo(92.9891 / 161.3578, 0.0001));
      expect(r.rupees['SGD'], closeTo(92.9891 / 1.2947, 0.0001));
    });

    test('currencies the feed does not carry are not invented', () {
      expect(rupeesFromFxFeed(feed).rupees.containsKey('SAR'), isFalse);
    });

    test('a feed without the rupee rate gives nothing', () {
      expect(rupeesFromFxFeed({'observations': []}).rupees, isEmpty);
    });

    test('bad values are skipped', () {
      final r = rupeesFromFxFeed({
        'observations': [
          {'instrument_id': 'USD.INR.RATE', 'value': 0},
          {'instrument_id': 'USD.AED.RATE', 'value': null},
        ],
      });
      expect(r.rupees, isEmpty);
    });
  });
}
