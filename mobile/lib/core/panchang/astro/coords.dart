import 'dart:math' as math;

import 'time_scale.dart';

/// Coordinate conversions and precession. Angles in radians unless a name says otherwise.
/// Method: Meeus, chapter 13 (ecliptic and equatorial) and chapter 21 (precession, equatorial angles ζ, z, θ).

class EclipticPoint {
  const EclipticPoint(this.lon, this.lat);

  /// Longitude, radians, in [0, 2π).
  final double lon;

  /// Latitude, radians.
  final double lat;
}

class EquatorialPoint {
  const EquatorialPoint(this.ra, this.dec);

  /// Right ascension, radians, in [0, 2π).
  final double ra;

  /// Declination, radians.
  final double dec;
}

/// Ecliptic (lon, lat) to equatorial (RA, Dec) for obliquity [eps] (radians).
EquatorialPoint eclipticToEquatorial(EclipticPoint p, double eps) {
  final sl = math.sin(p.lon), cl = math.cos(p.lon);
  final sb = math.sin(p.lat), cb = math.cos(p.lat);
  final se = math.sin(eps), ce = math.cos(eps);
  final ra = math.atan2(sl * ce - (sb / cb) * se, cl);
  final dec = math.asin(sb * ce + cb * se * sl);
  return EquatorialPoint(pmod(ra, 2 * math.pi), dec);
}

/// Equatorial (RA, Dec) to ecliptic (lon, lat) for obliquity [eps] (radians).
EclipticPoint equatorialToEcliptic(EquatorialPoint p, double eps) {
  final sa = math.sin(p.ra), ca = math.cos(p.ra);
  final sd = math.sin(p.dec), cd = math.cos(p.dec);
  final se = math.sin(eps), ce = math.cos(eps);
  final lon = math.atan2(sa * ce + (sd / cd) * se, ca);
  final lat = math.asin(sd * ce - cd * se * sa);
  return EclipticPoint(pmod(lon, 2 * math.pi), lat);
}

/// Precesses an equatorial position from the mean equator and equinox of J2000 to those of [jde] (Meeus equation 21.4).
EquatorialPoint precessFromJ2000(EquatorialPoint p, double jde) {
  final t = julianCenturies(jde);
  // Equatorial precession angles, arcseconds, Meeus equation 21.3.
  final zeta = (2306.2181 * t + 0.30188 * t * t + 0.017998 * t * t * t) * arcsecToRad;
  final z = (2306.2181 * t + 1.09468 * t * t + 0.018203 * t * t * t) * arcsecToRad;
  final theta = (2004.3109 * t - 0.42665 * t * t - 0.041833 * t * t * t) * arcsecToRad;

  final sd = math.sin(p.dec), cd = math.cos(p.dec);
  final sa = math.sin(p.ra + zeta), ca = math.cos(p.ra + zeta);
  final a = cd * sa;
  final b = math.cos(theta) * cd * ca - math.sin(theta) * sd;
  final c = math.sin(theta) * cd * ca + math.cos(theta) * sd;
  final ra = math.atan2(a, b) + z;
  final dec = math.asin(c.clamp(-1.0, 1.0));
  return EquatorialPoint(pmod(ra, 2 * math.pi), dec);
}

