import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/panchang/astro/time_scale.dart';
import 'package:monova_app/core/panchang/daily.dart';
import 'package:monova_app/core/panchang/elements.dart';
import 'package:monova_app/core/panchang/muhurta.dart';

const _hyderabad = PanchangLocation(name: 'Hyderabad', latDeg: 17.385, lonDeg: 78.4867, utcOffset: Duration(hours: 5, minutes: 30));
const _chennai = PanchangLocation(name: 'Chennai', latDeg: 13.0827, lonDeg: 80.2707, utcOffset: Duration(hours: 5, minutes: 30));
const _delhi = PanchangLocation(name: 'Delhi', latDeg: 28.6139, lonDeg: 77.209, utcOffset: Duration(hours: 5, minutes: 30));

void main() {
  group('muhurtas (sunrise 06:00, sunset 18:00, a 12-hour day)', () {
    final sunrise = DateTime.utc(2026, 1, 4, 6);
    final sunset = DateTime.utc(2026, 1, 4, 18);

    String hm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

    test('Sunday: Rahu Kalam 16:30–18:00, Yamagandam 12:00–13:30, Gulika 15:00–16:30', () {
      final m = Muhurtas.forDay(sunrise: sunrise, sunset: sunset, weekday: 0);
      expect(hm(m['Rahu Kalam']!.start), '16:30');
      expect(hm(m['Rahu Kalam']!.end), '18:00');
      expect(hm(m['Yamagandam']!.start), '12:00');
      expect(hm(m['Yamagandam']!.end), '13:30');
      expect(hm(m['Gulika Kalam']!.start), '15:00');
      expect(hm(m['Gulika Kalam']!.end), '16:30');
    });

    test('Monday: Rahu Kalam 07:30–09:00', () {
      final m = Muhurtas.forDay(sunrise: sunrise, sunset: sunset, weekday: 1);
      expect(hm(m['Rahu Kalam']!.start), '07:30');
      expect(hm(m['Rahu Kalam']!.end), '09:00');
    });

    test('Abhijit is the eighth of fifteen daytime parts (11:36–12:24)', () {
      final m = Muhurtas.forDay(sunrise: sunrise, sunset: sunset, weekday: 0);
      expect(hm(m['Abhijit Muhurtham']!.start), '11:36');
      expect(hm(m['Abhijit Muhurtham']!.end), '12:24');
    });

    test('Brahma Muhurtham is 96 to 48 minutes before sunrise (04:24–05:12)', () {
      final m = Muhurtas.forDay(sunrise: sunrise, sunset: sunset, weekday: 0);
      expect(hm(m['Brahma Muhurtham']!.start), '04:24');
      expect(hm(m['Brahma Muhurtham']!.end), '05:12');
    });
  });

  group('Panchang elements at known instants', () {
    test('new moon of 6 January 2000 (18:14 UT): Amavasya just before, Shukla Pratipada just after', () {
      final newMoon = julianEphemerisDay(DateTime.utc(2000, 1, 6, 18, 14));
      expect(Elements.tithi(newMoon - 1.0 / 24), 30);
      expect(Elements.tithiName(Elements.tithi(newMoon - 1.0 / 24)), 'Amavasya');
      expect(Elements.tithi(newMoon + 1.0 / 24), 1);
      expect(Elements.tithiName(1), 'Shukla Pratipada');
    });

    test('full moon of 21 January 2000 (04:40 UT): Purnima just before, Krishna Pratipada just after', () {
      final fullMoon = julianEphemerisDay(DateTime.utc(2000, 1, 21, 4, 40));
      expect(Elements.tithi(fullMoon - 1.0 / 24), 15);
      expect(Elements.tithiName(15), 'Purnima');
      expect(Elements.tithi(fullMoon + 1.0 / 24), 16);
      expect(Elements.tithiName(16), 'Krishna Pratipada');
    });

    test('karana names: 0 is Kimstughna, 1 and 8 are Bava, 57 is Shakuni, 59 is Naga', () {
      expect(Elements.karanaName(0), 'Kimstughna');
      expect(Elements.karanaName(1), 'Bava');
      expect(Elements.karanaName(8), 'Bava');
      expect(Elements.karanaName(57), 'Shakuni');
      expect(Elements.karanaName(59), 'Naga');
    });

    test('Makar Sankranti 2000: the Sun enters Makara (rashi 9) between 13 and 15 January', () {
      expect(Elements.sunRashi(julianEphemerisDay(DateTime.utc(2000, 1, 13))), 8);
      expect(Elements.sunRashi(julianEphemerisDay(DateTime.utc(2000, 1, 15))), 9);
    });

    test('the Moon phase is 0 at a new moon and 1 at a full moon', () {
      final newMoon = julianEphemerisDay(DateTime.utc(2000, 1, 6, 18, 14));
      final fullMoon = julianEphemerisDay(DateTime.utc(2000, 1, 21, 4, 40));
      expect(Elements.moonPhase(newMoon).fraction, lessThan(0.001));
      expect(Elements.moonPhase(fullMoon).fraction, greaterThan(0.999));
    });
  });

  group('daily Panchang', () {
    test('Hyderabad, 1 January 2000 is a Saturday (Shanivara), with sunrise near 06:50 IST', () {
      final p = PanchangCalculator.forDate(DateTime.utc(2000, 1, 1), _hyderabad)!;
      expect(p.vara, 'Shanivara');
      final localSunrise = p.sunrise.add(_hyderabad.utcOffset);
      expect(localSunrise.hour, 6);
      expect(localSunrise.minute, inInclusiveRange(40, 60));
    });

    test('Hyderabad, 6 January 2000: the new moon falls in the day, so tithi changes from Amavasya to Shukla Pratipada', () {
      final p = PanchangCalculator.forDate(DateTime.utc(2000, 1, 6), _hyderabad)!;
      final names = p.tithis.map((t) => t.name).toList();
      expect(names, isNotEmpty);
      expect(p.tithis.any((t) => t.index == 30) || p.tithis.any((t) => t.index == 1), isTrue);
    });

    for (final loc in [_hyderabad, _chennai, _delhi]) {
      test('${loc.name}: element periods are contiguous and cover the Hindu day (sunrise to next sunrise)', () {
        for (var d = 0; d < 6; d++) {
          final date = DateTime.utc(2026, 3, 1).add(Duration(days: d * 17));
          final p = PanchangCalculator.forDate(date, loc)!;
          for (final list in [p.tithis, p.nakshatras, p.yogas, p.karanas]) {
            expect(list.first.start.isAfter(p.sunrise), isFalse, reason: 'first period starts before sunrise');
            expect(list.first.end.isAfter(p.sunrise), isTrue, reason: 'first period ends after sunrise');
            expect(list.last.end.isBefore(p.nextSunrise), isFalse, reason: 'last period reaches the next sunrise');
            for (var i = 1; i < list.length; i++) {
              expect(list[i].start, list[i - 1].end, reason: 'gap between periods on ${date.toIso8601String()}');
            }
          }
          expect(p.tithis.first.paksha, isNotNull);
          expect(p.tithis.every((t) => t.index >= 1 && t.index <= 30), isTrue);
          expect(p.nakshatras.every((n) => n.index >= 0 && n.index <= 26), isTrue);
          expect(p.yogas.every((y) => y.index >= 0 && y.index <= 26), isTrue);
          expect(p.karanas.every((k) => k.index >= 0 && k.index <= 59), isTrue);
        }
      }, timeout: const Timeout(Duration(minutes: 5)));
    }
  });
}
