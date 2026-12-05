import 'dart:math' as math;

import 'data/nutation_table.dart';
import 'time_scale.dart';

/// Nutation and obliquity of the ecliptic. Meeus, Astronomical Algorithms, chapter 22 (full 63-term series).
class Nutation {
  const Nutation({required this.dPsi, required this.dEps});

  /// Nutation in longitude, radians.
  final double dPsi;

  /// Nutation in obliquity, radians.
  final double dEps;

  /// Nutation in longitude and obliquity at [jde].
  factory Nutation.at(double jde) {
    final t = julianCenturies(jde);
    final d = horner(t, [297.85036, 445267.11148, -0.0019142, 1 / 189474]) * degToRad;
    final m = horner(t, [357.52772, 35999.05034, -0.0001603, -1 / 300000]) * degToRad;
    final n = horner(t, [134.96298, 477198.867398, 0.0086972, 1 / 56250]) * degToRad;
    final f = horner(t, [93.27191, 483202.017538, -0.0036825, 1 / 327270]) * degToRad;
    final om = horner(t, [125.04452, -1934.136261, 0.0020708, 1 / 450000]) * degToRad;

    var dPsi = 0.0;
    var dEps = 0.0;
    // Summed smallest-first, as in the reference, to keep rounding error down.
    for (var i = meeusTable22A.length - 1; i >= 0; i--) {
      final r = meeusTable22A[i];
      final arg = r[0] * d + r[1] * m + r[2] * n + r[3] * f + r[4] * om;
      dPsi += math.sin(arg) * (r[5] + r[6] * t);
      dEps += math.cos(arg) * (r[7] + r[8] * t);
    }
    // Table values are in units of 0.0001 arcseconds.
    const unit = 0.0001 * arcsecToRad;
    return Nutation(dPsi: dPsi * unit, dEps: dEps * unit);
  }
}

/// Mean obliquity of the ecliptic at [jde], in radians (Meeus equation 22.2).
double meanObliquity(double jde) {
  final t = julianCenturies(jde);
  final arcsec = horner(t, [23 * 3600 + 26 * 60 + 21.448, -46.815, -0.00059, 0.001813]);
  return arcsec * arcsecToRad;
}

/// True obliquity of the ecliptic (mean obliquity plus nutation in obliquity), radians.
double trueObliquity(double jde, Nutation nut) => meanObliquity(jde) + nut.dEps;
