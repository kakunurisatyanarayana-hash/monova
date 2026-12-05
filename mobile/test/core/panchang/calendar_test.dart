import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/panchang/astro/time_scale.dart';
import 'package:monova_app/core/panchang/calendar.dart';
import 'package:monova_app/core/panchang/daily.dart';
import 'package:monova_app/core/panchang/intervals.dart';

const _hyderabad = PanchangLocation(name: 'Hyderabad', latDeg: 17.385, lonDeg: 78.4867, utcOffset: Duration(hours: 5, minutes: 30));

void main() {
  group('month naming (pure rules on given new moons and sankrantis)', () {
    test('a month with one sankranti takes the rashi name; a month with none is Adhika and takes the next name', () {
      final newMoons = [0.0, 30.0, 60.0, 90.0, 120.0, 150.0];
      final sankrantis = [
        const Sankranti(jde: 10, rashi: 11), // Meena → Phalguna
        const Sankranti(jde: 65, rashi: 0), // Mesha → Chaitra
        const Sankranti(jde: 95, rashi: 1), // Vrishabha → Vaishakha
        const Sankranti(jde: 125, rashi: 2), // Mithuna → Jyeshtha
      ];
      final months = HinduCalendar.classify(newMoons, sankrantis);
      expect(months.map((m) => m.name).toList(), ['Phalguna', 'Chaitra', 'Chaitra', 'Vaishakha', 'Jyeshtha']);
      expect(months.map((m) => m.adhika).toList(), [false, true, false, false, false]);
    });

    test('a month with two sankrantis is flagged Kshaya', () {
      final newMoons = [0.0, 30.0, 60.0];
      final sankrantis = [
        const Sankranti(jde: 5, rashi: 6),
        const Sankranti(jde: 20, rashi: 7),
        const Sankranti(jde: 40, rashi: 8),
      ];
      final months = HinduCalendar.classify(newMoons, sankrantis);
      expect(months[0].kshaya, isTrue);
      expect(months[1].kshaya, isFalse);
    });

    test('Purnimanta: Shukla days keep the Amanta name; Krishna days take the next month\'s name', () {
      final chaitra = HinduCalendar.classify([0.0, 30.0, 60.0], [const Sankranti(jde: 5, rashi: 0)]).first;
      expect(HinduCalendar.purnimantaNameFor(chaitra, 3), 'Chaitra');
      expect(HinduCalendar.purnimantaNameFor(chaitra, 15), 'Chaitra');
      expect(HinduCalendar.purnimantaNameFor(chaitra, 20), 'Vaishakha');
      expect(HinduCalendar.purnimantaNameFor(chaitra, 30), 'Vaishakha');
    });
  });

  group('astronomical anchors', () {
    test('the new moon of 8 April 2024 (18:21 UT, a total solar eclipse) is found within 30 minutes', () {
      final from = julianEphemerisDay(DateTime.utc(2024, 3, 25));
      final to = julianEphemerisDay(DateTime.utc(2024, 4, 20));
      final moons = HinduCalendar.newMoonsBetween(from, to);
      expect(moons, hasLength(1));
      final found = utcFromJde(moons.first);
      expect(found.difference(DateTime.utc(2024, 4, 8, 18, 21)).inMinutes.abs(), lessThanOrEqualTo(30));
    });

    test('the Mesha sankranti of 2024 falls on 13 or 14 April', () {
      final from = julianEphemerisDay(DateTime.utc(2024, 4, 1));
      final to = julianEphemerisDay(DateTime.utc(2024, 4, 30));
      final s = HinduCalendar.sankrantisBetween(from, to);
      final mesha = s.firstWhere((x) => x.rashi == 0);
      final day = utcFromJde(mesha.jde).add(const Duration(hours: 5, minutes: 30));
      expect(day.month, 4);
      expect(day.day, inInclusiveRange(13, 14));
    });
  });

  group('Hindu dates', () {
    test('Ugadi 2024 (9 April, Hyderabad): Chaitra Shukla pratipada, Vikram Samvat 2081, Shaka Samvat 1946', () {
      final p = PanchangCalculator.forDate(DateTime.utc(2024, 4, 9), _hyderabad)!;
      final d = HinduCalendar.dateOf(p, _hyderabad);
      expect(d.amantaName, 'Chaitra');
      expect(d.paksha, 'Shukla');
      expect(d.tithi, 1);
      expect(d.vikramSamvat, 2081);
      expect(d.shakaSamvat, 1946);
    });

    test('2023 had an Adhika Shravana month from about 17 July to 16 August', () {
      final from = julianEphemerisDay(DateTime.utc(2023, 5, 1));
      final to = julianEphemerisDay(DateTime.utc(2023, 10, 1));
      final months = HinduCalendar.classify(
        HinduCalendar.newMoonsBetween(from, to),
        HinduCalendar.sankrantisBetween(from, to),
      );
      final adhika = months.where((m) => m.adhika).toList();
      expect(adhika, hasLength(1));
      expect(adhika.first.name, 'Shravana');
      final start = utcFromJde(adhika.first.startJde);
      expect(start.month, 7);
      expect(start.day, inInclusiveRange(16, 19));
    });
  });
}
