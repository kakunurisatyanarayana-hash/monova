import 'dart:math' as math;

import 'data/moon_tables.dart';
import 'nutation.dart';
import 'time_scale.dart';

/// The apparent geocentric position of the Moon.
class MoonPosition {
  const MoonPosition({required this.lon, required this.lat, required this.distanceKm});

  /// Apparent ecliptic longitude, radians in [0, 2π), referred to the true equinox of date.
  final double lon;

  /// Ecliptic latitude, radians.
  final double lat;

  /// Earth–Moon distance, kilometres.
  final double distanceKm;

  /// Equatorial horizontal parallax, radians.
  double get parallax => math.asin(6378.14 / distanceKm);
}

/// The Moon's position from the full series of Meeus, Astronomical Algorithms, chapter 47 (Tables 47.A and 47.B).
/// Meeus states an accuracy of about 10″ in longitude. The tests measure the error against the published example
/// and against an independent lunar theory; see test/core/panchang/astro_test.dart.
class Moon {
  /// Apparent geocentric position of the Moon at [jde] (TT).
  static MoonPosition apparent(double jde) {
    final t = julianCenturies(jde);

    // Mean longitude of the Moon, mean elongation, mean anomalies and argument of latitude (degrees).
    final lPrime = horner(t, [218.3164477, 481267.88123421, -0.0015786, 1 / 538841, -1 / 65194000]) * degToRad;
    final d = horner(t, [297.8501921, 445267.1114034, -0.0018819, 1 / 545868, -1 / 113065000]) * degToRad;
    final m = horner(t, [357.5291092, 35999.0502909, -0.0001536, 1 / 24490000]) * degToRad;
    final mPrime = horner(t, [134.9633964, 477198.8675055, 0.0087414, 1 / 69699, -1 / 14712000]) * degToRad;
    final f = horner(t, [93.2720950, 483202.0175233, -0.0036539, -1 / 3526000, 1 / 863310000]) * degToRad;

    // Additional arguments (Meeus, page 338).
    final a1 = (119.75 + 131.849 * t) * degToRad;
    final a2 = (53.09 + 479264.29 * t) * degToRad;
    final a3 = (313.45 + 481266.484 * t) * degToRad;

    // Eccentricity correction for terms with M (Earth's orbit) in their argument.
    final e = horner(t, [1, -0.002516, -0.0000074]);
    final e2 = e * e;

    var sumL = 3958 * math.sin(a1) + 1962 * math.sin(lPrime - f) + 318 * math.sin(a2);
    var sumR = 0.0;
    var sumB = -2235 * math.sin(lPrime) +
        382 * math.sin(a3) +
        175 * math.sin(a1 - f) +
        175 * math.sin(a1 + f) +
        127 * math.sin(lPrime - mPrime) -
        115 * math.sin(lPrime + mPrime);

    for (final row in meeusTableA) {
      final arg = row[0] * d + row[1] * m + row[2] * mPrime + row[3] * f;
      final factor = _eFactor(row[1].round().abs(), e, e2);
      sumL += row[4] * math.sin(arg) * factor;
      sumR += row[5] * math.cos(arg) * factor;
    }
    for (final row in meeusTableB) {
      final arg = row[0] * d + row[1] * m + row[2] * mPrime + row[3] * f;
      final factor = _eFactor(row[1].round().abs(), e, e2);
      sumB += row[4] * math.sin(arg) * factor;
    }

    // Geometric position referred to the mean equinox of date (Meeus equations 47.1 to 47.6).
    final lonMean = pmod(lPrime * radToDeg, 360.0) * degToRad;
    final lonMeanEquinox = lonMean + sumL * 1e-6 * degToRad;
    final lat = sumB * 1e-6 * degToRad;
    final distanceKm = 385000.56 + sumR * 1e-3;

    // Apparent: add nutation in longitude.
    final nut = Nutation.at(jde);
    final lon = pmod(lonMeanEquinox + nut.dPsi, 2 * math.pi);
    return MoonPosition(lon: lon, lat: lat, distanceKm: distanceKm);
  }

  static double _eFactor(int mPower, double e, double e2) {
    if (mPower == 0) return 1.0;
    if (mPower == 1) return e;
    return e2; // |M| = 2
  }
}
