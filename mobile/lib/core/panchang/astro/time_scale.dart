/// Time scales and polynomial helpers for the astronomy engine. Pure Dart.
///
/// Dates: Julian Day (JD) on UT, Julian Ephemeris Day (JDE) on TT. TT = UT + ΔT.
/// Method: Meeus, Astronomical Algorithms (2nd ed.), chapter 7 (Julian day) and chapter 10 (ΔT).
/// The ΔT polynomials are the Espenak & Meeus approximations, as used in the MIT-licensed "astronomia" package.
library;

import 'dart:math' as math;

const double degToRad = math.pi / 180.0;
const double radToDeg = 180.0 / math.pi;
const double arcsecToRad = math.pi / (180.0 * 3600.0);
const double j2000 = 2451545.0;

/// Julian Day on the UT scale for a UTC [DateTime] (Gregorian calendar, Meeus chapter 7).
double julianDayUt(DateTime utc) {
  final u = utc.toUtc();
  var year = u.year;
  var month = u.month;
  final dayFraction = (u.day + (u.hour + (u.minute + (u.second + u.millisecond / 1000.0) / 60.0) / 60.0) / 24.0);
  if (month <= 2) {
    year -= 1;
    month += 12;
  }
  final a = (year / 100).floor();
  final b = 2 - a + (a / 4).floor();
  return (365.25 * (year + 4716)).floorToDouble() + (30.6001 * (month + 1)).floorToDouble() + dayFraction + b - 1524.5;
}

/// Converts a Julian Day on the UT scale back to a UTC [DateTime] (Meeus chapter 7, inverse).
DateTime dateTimeFromJulianDayUt(double jd) {
  final z0 = (jd + 0.5).floor();
  final f = jd + 0.5 - z0;
  var a = z0.toDouble();
  if (z0 >= 2299161) {
    final alpha = ((z0 - 1867216.25) / 36524.25).floor();
    a = (z0 + 1 + alpha - (alpha / 4).floor()).toDouble();
  }
  final b = a + 1524;
  final c = ((b - 122.1) / 365.25).floor();
  final d = (365.25 * c).floor();
  final e = ((b - d) / 30.6001).floor();
  final day = b - d - (30.6001 * e).floor() + f;
  final month = e < 14 ? e - 1 : e - 13;
  final year = month > 2 ? c - 4716 : c - 4715;
  final dayInt = day.floor();
  final fracMs = ((day - dayInt) * 86400000).round();
  return DateTime.utc(year, month, dayInt).add(Duration(milliseconds: fracMs));
}

/// ΔT = TT − UT in seconds. Espenak & Meeus polynomials; accurate to a few seconds for 1900–2100.
double deltaTSeconds(double decimalYear) {
  final y = decimalYear;
  if (y < -500) {
    final u = (y - 1820) / 100;
    return -20 + 32 * u * u;
  }
  if (y < 500) {
    final u = y / 100;
    return horner(u, [10583.6, -1014.41, 33.78311, -5.952053, -0.1798452, 0.022174192, 0.0090316521]);
  }
  if (y < 1600) {
    final u = (y - 1000) / 100;
    return horner(u, [1574.2, -556.01, 71.23472, 0.319781, -0.8503463, -0.005050998, 0.0083572073]);
  }
  if (y < 1900) {
    final t = y - 1600;
    return 120 - 0.9808 * t - 0.01532 * t * t + t * t * t / 7129;
  }
  if (y < 2005) {
    return _historicDeltaT(y);
  }
  if (y < 2050) {
    final t = y - 2000;
    return horner(t, [62.92, 0.32217, 0.005589]);
  }
  if (y < 2150) {
    final u = (y - 1820) / 100;
    return -20 + 32 * u * u - 0.5628 * (2150 - y);
  }
  final u = (y - 1820) / 100;
  return -20 + 32 * u * u;
}

/// ΔT for 1900–2005 by linear interpolation between published values for every ten years (IERS and USNO
/// yearly figures, rounded to 0.1 s). Within about 1 s of the published series at the knots, and within a few
/// seconds between them. That is far finer than any Panchangam boundary needs.
const _deltaTYears = [1900.0, 1910.0, 1920.0, 1930.0, 1940.0, 1950.0, 1960.0, 1970.0, 1980.0, 1990.0, 2000.0, 2005.0];
const _deltaTSec = [-2.7, 10.7, 21.2, 24.0, 24.3, 29.1, 33.2, 40.2, 50.5, 56.9, 63.8, 64.7];

double _historicDeltaT(double y) {
  if (y <= _deltaTYears.first) return _deltaTSec.first;
  for (var i = 0; i < _deltaTYears.length - 1; i++) {
    final y0 = _deltaTYears[i], y1 = _deltaTYears[i + 1];
    if (y < y1) {
      final f = (y - y0) / (y1 - y0);
      return _deltaTSec[i] + f * (_deltaTSec[i + 1] - _deltaTSec[i]);
    }
  }
  return _deltaTSec.last;
}

/// Julian Ephemeris Day (TT) for a UTC [DateTime].
double julianEphemerisDay(DateTime utc) {
  final jd = julianDayUt(utc);
  final year = decimalYearFromJd(jd);
  return jd + deltaTSeconds(year) / 86400.0;
}

/// Decimal year used by the ΔT polynomials (Meeus, chapter 10 convention).
double decimalYearFromJd(double jd) => 2000.0 + (jd - j2000) / 365.25;

/// Julian centuries from J2000.0 for a JDE (TT).
double julianCenturies(double jde) => (jde - j2000) / 36525.0;

/// Evaluates c0 + c1·x + c2·x² + ... (Horner's rule).
double horner(double x, List<double> coeffs) {
  var r = 0.0;
  for (var i = coeffs.length - 1; i >= 0; i--) {
    r = r * x + coeffs[i];
  }
  return r;
}

/// Wraps [x] into [0, m).
double pmod(double x, double m) {
  final r = x % m;
  return r < 0 ? r + m : r;
}

/// Wraps an angle in degrees into [0, 360).
double normDeg(double deg) => pmod(deg, 360.0);
