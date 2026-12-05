import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/panchang/festivals/photos.dart';
import 'package:monova_app/core/panchang/festivals/traditions.dart';

void main() {
  group('Western Easter', () {
    test('Easter Sunday 2026 is 5 April', () {
      expect(easterSunday(2026), DateTime.utc(2026, 4, 5));
    });

    test('Good Friday 2026 is 3 April and Ascension is 14 May', () {
      final days = traditionalDaysInYear(2026);
      DateTime dateOf(String id) => days.firstWhere((d) => d.festival.id == id).date;
      expect(dateOf('good_friday'), DateTime.utc(2026, 4, 3));
      expect(dateOf('ascension'), DateTime.utc(2026, 5, 14));
      expect(dateOf('christmas'), DateTime.utc(2026, 12, 25));
    });

    test('Tulsi Pujan Diwas is on 25 December and tagged as a Hindu observance', () {
      final day = traditionalDaysInYear(2026).firstWhere((d) => d.festival.id == 'tulsi_pujan_diwas');
      expect(day.date, DateTime.utc(2026, 12, 25));
      expect(day.festival.tradition, 'hindu');
    });

    test('Easter Sunday is always a Sunday', () {
      for (var y = 1990; y <= 2060; y++) {
        expect(easterSunday(y).weekday, DateTime.sunday, reason: 'year $y');
      }
    });
  });

  group('Julian Day Number', () {
    test('1 January 2000 is JDN 2451545', () {
      expect(jdnFromGregorian(2000, 1, 1), 2451545);
    });

    test('round trip Gregorian -> JDN -> Gregorian', () {
      for (final date in [DateTime.utc(1999, 12, 31), DateTime.utc(2024, 2, 29), DateTime.utc(2026, 12, 5)]) {
        final back = gregorianFromJdn(jdnFromGregorian(date.year, date.month, date.day));
        expect(back, date);
      }
    });
  });

  group('Islamic dates (tabular, approximate)', () {
    bool within(DateTime a, DateTime b, int days) => a.difference(b).inDays.abs() <= days;

    test('Ramadan 2026 begins about 18 February', () {
      final day = traditionalDaysInYear(2026).firstWhere((d) => d.festival.id == 'ramadan_start').date;
      expect(within(day, DateTime.utc(2026, 2, 18), 2), isTrue, reason: 'got $day');
    });

    test('Eid al-Fitr 2026 is about 20 March', () {
      final day = traditionalDaysInYear(2026).firstWhere((d) => d.festival.id == 'eid_al_fitr').date;
      expect(within(day, DateTime.utc(2026, 3, 20), 2), isTrue, reason: 'got $day');
    });

    test('each Islamic festival occurs once in a Gregorian year', () {
      final days = traditionalDaysInYear(2026);
      final ids = [for (final d in days) if (d.festival.kind == FixedKind.islamic) d.festival.id];
      expect(ids.toSet().length, ids.length);
    });

    test('Hijri round trip keeps the day', () {
      final jdn = jdnFromGregorian(2026, 3, 20);
      final h = hijriFromJdn(jdn);
      expect(jdnFromHijri(h.year, h.month, h.day), jdn);
    });
  });

  test('every tradition in fixedFestivals has a label', () {
    for (final f in fixedFestivals) {
      expect(traditionLabels.containsKey(f.tradition), isTrue, reason: f.id);
    }
  });

  test('international days fall on their dates in 2026', () {
    final days = traditionalDaysInYear(2026);
    DateTime dateOf(String id) => days.firstWhere((d) => d.festival.id == id).date;
    expect(dateOf('yoga_day'), DateTime.utc(2026, 6, 21));
    expect(dateOf('womens_day'), DateTime.utc(2026, 3, 8));
    expect(dateOf('human_rights_day'), DateTime.utc(2026, 12, 10));
    // Mother's Day: second Sunday of May. Father's Day: third Sunday of June.
    expect(dateOf('mothers_day'), DateTime.utc(2026, 5, 10));
    expect(dateOf('fathers_day'), DateTime.utc(2026, 6, 21));
  });

  test('every bundled festival photo file exists', () {
    for (final p in festivalPhotos.values) {
      expect(File(p.asset).existsSync(), isTrue, reason: p.asset);
    }
  });
}
