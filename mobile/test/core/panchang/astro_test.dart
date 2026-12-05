import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/panchang/astro/ayanamsa.dart';
import 'package:monova_app/core/panchang/astro/coords.dart';
import 'package:monova_app/core/panchang/astro/moon.dart';
import 'package:monova_app/core/panchang/astro/nutation.dart';
import 'package:monova_app/core/panchang/astro/rise_set.dart';
import 'package:monova_app/core/panchang/astro/sun.dart';
import 'package:monova_app/core/panchang/astro/time_scale.dart';

/// Degrees from a DMS-style value, for readable expectations.
double dms(double d, double m, double s) => d + m / 60 + s / 3600;

double angDiffDeg(double a, double b) {
  var d = (a - b) % 360.0;
  if (d > 180) d -= 360;
  if (d < -180) d += 360;
  return d.abs();
}

void main() {
  group('time scales', () {
    test('Meeus example 7.a: 1957 October 4.81 UT is JD 2436116.31', () {
      final jd = julianDayUt(DateTime.utc(1957, 10, 4, 19, 26, 24));
      expect(jd, closeTo(2436116.31, 0.00001));
    });

    test('2000 January 1 12:00 UT is J2000.0', () {
      expect(julianDayUt(DateTime.utc(2000, 1, 1, 12)), closeTo(j2000, 1e-9));
    });

    test('Julian day round-trips to the same instant to the millisecond', () {
      final dt = DateTime.utc(2026, 12, 5, 6, 42, 17, 250);
      final back = dateTimeFromJulianDayUt(julianDayUt(dt));
      expect(back.difference(dt).inMilliseconds.abs(), lessThanOrEqualTo(1));
    });

    test('delta T near 2000 is about 63.8 seconds, and near 1950 about 29 seconds', () {
      expect(deltaTSeconds(2000.0), closeTo(63.86, 0.1));
      expect(deltaTSeconds(1950.0), closeTo(29.1, 1.0));
    });
  });

  group('nutation and obliquity (Meeus example 22.a, JDE 2446895.5)', () {
    const jde = 2446895.5;
    final nut = Nutation.at(jde);

    test('nutation in longitude is −3.788″', () {
      expect(nut.dPsi / arcsecToRad, closeTo(-3.788, 0.01));
    });

    test('nutation in obliquity is +9.443″', () {
      expect(nut.dEps / arcsecToRad, closeTo(9.443, 0.01));
    });

    test('mean obliquity is 23° 26′ 27.407″', () {
      expect(meanObliquity(jde) / arcsecToRad, closeTo(dms(23, 26, 27.407) * 3600, 0.01));
    });
  });

  group('Moon (Meeus example 47.a, JDE 2448724.5, 1992 April 12 0h TD)', () {
    const jde = 2448724.5;

    test('geometric longitude referred to the mean equinox is 133.162655°', () {
      final m = Moon.apparent(jde);
      final meanEquinoxLon = m.lon - Nutation.at(jde).dPsi;
      expect(angDiffDeg(meanEquinoxLon * radToDeg, 133.162655), lessThan(0.0001));
    });

    test('latitude is −3.229126°', () {
      final m = Moon.apparent(jde);
      expect(m.lat * radToDeg, closeTo(-3.229126, 0.0001));
    });

    test('distance is 368 409.7 km', () {
      expect(Moon.apparent(jde).distanceKm, closeTo(368409.7, 1.0));
    });
  });

  group('Sun (VSOP87B, Earth series) against published instants', () {
    // USNO and Meeus equinox and solstice instants for 2000, as TT: UT plus ΔT.
    double jdeOf(DateTime utc) => julianEphemerisDay(utc);

    test('March equinox 2000 (07:35 UT): apparent longitude is 0°', () {
      final lon = Sun.apparent(jdeOf(DateTime.utc(2000, 3, 20, 7, 35))).lon * radToDeg;
      expect(angDiffDeg(lon, 0.0), lessThan(0.0005));
    });

    test('June solstice 2000 (01:48 UT): apparent longitude is 90°', () {
      final lon = Sun.apparent(jdeOf(DateTime.utc(2000, 6, 21, 1, 48))).lon * radToDeg;
      expect(angDiffDeg(lon, 90.0), lessThan(0.0005));
    });

    test('September equinox 2000 (17:27 UT): apparent longitude is 180°', () {
      final lon = Sun.apparent(jdeOf(DateTime.utc(2000, 9, 22, 17, 27))).lon * radToDeg;
      expect(angDiffDeg(lon, 180.0), lessThan(0.0005));
    });

    test('Earth–Sun distance on 2 January is near perihelion, about 0.9833 AU', () {
      final r = Sun.apparent(jdeOf(DateTime.utc(2000, 1, 3))).distanceAu;
      expect(r, closeTo(0.9833, 0.0005));
    });
  });

  group('Moon phases (USNO times, 2000)', () {
    test('new moon 6 January 2000 at 18:14 UT: Moon and Sun share a longitude', () {
      final jde = julianEphemerisDay(DateTime.utc(2000, 1, 6, 18, 14));
      final diff = (Moon.apparent(jde).lon - Sun.apparent(jde).lon) * radToDeg;
      expect(angDiffDeg(diff, 0.0), lessThan(0.01));
    });

    test('full moon 21 January 2000 at 04:40 UT: Moon and Sun are 180° apart', () {
      final jde = julianEphemerisDay(DateTime.utc(2000, 1, 21, 4, 40));
      final diff = (Moon.apparent(jde).lon - Sun.apparent(jde).lon) * radToDeg;
      expect(angDiffDeg(diff, 180.0), lessThan(0.01));
    });
  });

  group('Lahiri ayanamsa', () {
    test('is 23° 51′ 11″ at J2000.0', () {
      expect(Ayanamsa.lahiriDeg(j2000), closeTo(dms(23, 51, 11), 0.0001));
    });

    test('sidereal longitude is tropical minus ayanamsa, in [0, 360)', () {
      final s = Ayanamsa.siderealDeg(10.0, j2000);
      expect(s, closeTo(10.0 - Ayanamsa.lahiriDeg(j2000) + 360, 0.000001));
      expect(Ayanamsa.siderealDeg(5.0, j2000), inInclusiveRange(0, 360));
    });
  });

  group('precession', () {
    test('a point at RA 0, Dec 0 moves in RA by ζ + z, about 1.2816° in one century', () {
      // Meeus equations 21.3 and 21.4: for this point the RA shift is ζ + z at t = 1 century.
      // ζ = 2306.5380″ and z = 2307.3310″, so ζ + z = 4613.869″ = 1.281630°.
      const p = EquatorialPoint(0.0, 0.0);
      final later = precessFromJ2000(p, j2000 + 36525.0);
      expect(later.ra * radToDeg, closeTo(1.281630, 0.001));
    });
  });

  group('rise and set', () {
    test('equator at the March 2000 equinox: day length is about 12 h 7 min (refraction included)', () {
      final events = RiseSet.sun(startUtc: DateTime.utc(2000, 3, 20), latDeg: 0, lonDeg: 0);
      final rise = events.firstWhere((e) => e.rising).time;
      final set = events.firstWhere((e) => !e.rising).time;
      final dayLength = set.difference(rise).inMinutes;
      expect(dayLength, inInclusiveRange(12 * 60 + 4, 12 * 60 + 10));
    });

    test('sunrise at the equator on the equinox is near 06:00 local apparent time', () {
      final events = RiseSet.sun(startUtc: DateTime.utc(2000, 3, 20), latDeg: 0, lonDeg: 0);
      final rise = events.firstWhere((e) => e.rising).time;
      expect(rise.hour, 6);
    });

    test('consecutive moonrises are about 24 h 50 min apart (the Moon rises about 50 minutes later each day)', () {
      DateTime moonriseOn(DateTime d) => RiseSet.moon(startUtc: d, latDeg: 17.4, lonDeg: 78.5).firstWhere((e) => e.rising).time;
      final day1 = moonriseOn(DateTime.utc(2000, 1, 10));
      final day2 = moonriseOn(DateTime.utc(2000, 1, 11));
      final gap = day2.difference(day1).inMinutes;
      expect(gap, inInclusiveRange(1440 + 20, 1440 + 80));
    });
  });

  group('misc', () {
    test('math helpers', () {
      expect(pmod(-1, 360), 359);
      expect(horner(2, [1, 2, 3]), 17); // 1 + 2·2 + 3·4
      expect(math.cos(0), 1);
    });
  });
}
