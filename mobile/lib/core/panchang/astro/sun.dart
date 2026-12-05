import 'dart:math' as math;

import 'coords.dart';
import 'data/vsop87_earth.dart';
import 'nutation.dart';
import 'time_scale.dart';

/// The apparent geocentric position of the Sun, referred to the true equinox of date.
class SunPosition {
  const SunPosition({required this.lon, required this.lat, required this.distanceAu});

  /// Apparent ecliptic longitude, radians in [0, 2π).
  final double lon;

  /// Ecliptic latitude, radians (about 0; the Sun stays within 1.2″ of the ecliptic).
  final double lat;

  /// Earth–Sun distance in astronomical units.
  final double distanceAu;
}

/// Heliocentric VSOP87B series for the Earth, reduced to the Sun's apparent geocentric position.
/// Bretagnon & Francou (1988) VSOP87B, with the FK5 correction and aberration as in Meeus, chapter 25 and 32.
class Sun {
  /// Apparent geocentric position of the Sun at [jde] (TT). Accuracy about 1″ in longitude (VSOP87 precision).
  static SunPosition apparent(double jde) {
    final t = julianCenturies(jde);
    final tau = t / 10.0;

    // Heliocentric Earth position, J2000 dynamical ecliptic. The series gives longitude, latitude (radians) and radius (AU).
    final earthLon = _vsop(vsopEarthL, tau);
    final earthLat = _vsop(vsopEarthB, tau);
    final r = _vsop(vsopEarthR, tau);

    // Geocentric Sun, J2000 frame.
    var lon = pmod(earthLon + math.pi, 2 * math.pi);
    var lat = -earthLat;

    // FK5 correction (Meeus, equations 25.9 and 32.x).
    final lonPrime = lon + (-1.397 * t - 0.00031 * t * t) * degToRad;
    final dLon = -0.09033 * arcsecToRad;
    final dLat = 0.03916 * arcsecToRad * (math.cos(lonPrime) - math.sin(lonPrime));
    lon += dLon;
    lat += dLat;

    // Mean equator and equinox of J2000 to those of date.
    final j2000Eps = meanObliquity(j2000);
    final equatorJ2000 = eclipticToEquatorial(EclipticPoint(lon, lat), j2000Eps);
    final equatorDate = precessFromJ2000(equatorJ2000, jde);
    final ecliptic = equatorialToEcliptic(equatorDate, meanObliquity(jde));

    // Nutation in longitude and aberration (constant 20.4898″ divided by the distance in AU).
    final nut = Nutation.at(jde);
    final aberration = -20.4898 * arcsecToRad / r;
    final apparentLon = pmod(ecliptic.lon + nut.dPsi + aberration, 2 * math.pi);

    return SunPosition(lon: apparentLon, lat: ecliptic.lat, distanceAu: r);
  }

  /// Evaluates a VSOP87 series: Σ_p τ^p · Σ_k A_k cos(B_k + C_k τ).
  static double _vsop(List<List<List<double>>> series, double tau) {
    final coeffs = <double>[];
    for (final power in series) {
      var s = 0.0;
      for (final term in power) {
        s += term[0] * math.cos(term[1] + term[2] * tau);
      }
      coeffs.add(s);
    }
    return horner(tau, coeffs);
  }
}
