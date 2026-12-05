import 'dart:math' as math;

import 'coords.dart';
import 'moon.dart';
import 'nutation.dart';
import 'sun.dart';
import 'time_scale.dart';

/// Rising and setting of the Sun and Moon at an observer's location.
///
/// Method: the altitude of the body is sampled through the day and each sign change is refined to about a
/// tenth of a second by bisection. The standard altitude follows Meeus, chapter 15:
///   Sun:  h0 = −0.8333° (refraction 34′ plus the Sun's semi-diameter 16′).
///   Moon: h0 = 0.7275·π − 0.5667°, where π is the Moon's horizontal parallax.
/// Positions are geocentric; the Moon's topocentric parallax is taken into account only through h0.
class RiseSet {
  RiseSet._();

  static const double _sunH0Deg = -0.8333;

  /// Events between [startUtc] and [startUtc] + 24 h, for the observer at [latDeg] north and [lonDeg] east.
  static List<RiseSetEvent> sun({required DateTime startUtc, required double latDeg, required double lonDeg}) {
    return _events(
      startUtc: startUtc,
      latDeg: latDeg,
      lonDeg: lonDeg,
      altitudeFn: (jde) {
        final s = Sun.apparent(jde);
        return _Body(s.lon, s.lat, null);
      },
      h0Fn: (_) => _sunH0Deg * degToRad,
    );
  }

  /// Moonrise and moonset in the same window.
  static List<RiseSetEvent> moon({required DateTime startUtc, required double latDeg, required double lonDeg}) {
    return _events(
      startUtc: startUtc,
      latDeg: latDeg,
      lonDeg: lonDeg,
      altitudeFn: (jde) {
        final m = Moon.apparent(jde);
        return _Body(m.lon, m.lat, m.parallax);
      },
      h0Fn: (body) {
        final p = body.parallax!;
        return (0.7275 * p - 0.5667 * degToRad);
      },
    );
  }

  static List<RiseSetEvent> _events({
    required DateTime startUtc,
    required double latDeg,
    required double lonDeg,
    required _Body Function(double jde) altitudeFn,
    required double Function(_Body body) h0Fn,
  }) {
    final lat = latDeg * degToRad;
    final lon = lonDeg * degToRad;
    final jdStart = julianDayUt(startUtc);
    final deltaT = deltaTSeconds(decimalYearFromJd(jdStart)) / 86400.0;

    // Signed altitude above the standard altitude, as a function of UT Julian day.
    double f(double jdUt) {
      final jde = jdUt + deltaT;
      final body = altitudeFn(jde);
      final eq = eclipticToEquatorial(EclipticPoint(body.lon, body.lat), trueObliquity(jde, Nutation.at(jde)));
      final theta = apparentSiderealRad(jdUt, jde);
      final hourAngle = theta + lon - eq.ra;
      final sinAlt = math.sin(lat) * math.sin(eq.dec) + math.cos(lat) * math.cos(eq.dec) * math.cos(hourAngle);
      final alt = math.asin(sinAlt.clamp(-1.0, 1.0));
      return alt - h0Fn(body);
    }

    const stepDays = 10.0 / (24 * 60);
    final events = <RiseSetEvent>[];
    var t0 = jdStart;
    var f0 = f(t0);
    final end = jdStart + 1.0;
    while (t0 < end) {
      final t1 = math.min(t0 + stepDays, end);
      final f1 = f(t1);
      if (f0 == 0 || (f0 < 0) != (f1 < 0)) {
        final root = _bisect(f, t0, t1, f0);
        events.add(RiseSetEvent(dateTimeFromJulianDayUt(root), rising: f1 > f0));
      }
      t0 = t1;
      f0 = f1;
    }
    return events;
  }

  static double _bisect(double Function(double) f, double a, double b, double fa) {
    var lo = a, hi = b, flo = fa;
    for (var i = 0; i < 60; i++) {
      final mid = 0.5 * (lo + hi);
      final fm = f(mid);
      if ((fm < 0) == (flo < 0)) {
        lo = mid;
        flo = fm;
      } else {
        hi = mid;
      }
      if (hi - lo < 1e-7) break; // about a hundredth of a second
    }
    return 0.5 * (lo + hi);
  }
}

/// A rise or a set. [time] is in UTC.
class RiseSetEvent {
  const RiseSetEvent(this.time, {required this.rising});

  final DateTime time;

  /// True for a rise, false for a set.
  final bool rising;
}

class _Body {
  const _Body(this.lon, this.lat, this.parallax);

  final double lon;
  final double lat;

  /// Horizontal parallax in radians (Moon only).
  final double? parallax;
}

/// Apparent Greenwich sidereal time in radians (Meeus, equations 12.4 and 22.1).
double apparentSiderealRad(double jdUt, double jde) {
  final t = (jdUt - j2000) / 36525.0;
  final gmst = 280.46061837 + 360.98564736629 * (jdUt - j2000) + 0.000387933 * t * t - t * t * t / 38710000.0;
  final nut = Nutation.at(jde);
  final eq = nut.dPsi * radToDeg * math.cos(trueObliquity(jde, nut));
  return pmod(gmst + eq, 360.0) * degToRad;
}
