import 'time_scale.dart';

/// Ayanamsa: the angle between the tropical and sidereal zodiacs. Lahiri (Chitrapaksha) is the default for Panchangam.
///
/// The value at J2000.0 is 23° 51′ 11″ (23.853056°), and the general precession rate is 50.2388475″ per year.
/// This linear model is accurate to a few arcseconds within a few decades of J2000. The validation report
/// records the measured differences against published Lahiri values. A higher-order model is a later refinement.
class Ayanamsa {
  static const double lahiriAtJ2000Deg = 23.853056;
  static const double precessionArcsecPerYear = 50.2388475;

  /// Lahiri ayanamsa in degrees at [jde] (TT).
  static double lahiriDeg(double jde) {
    final years = (jde - j2000) / 365.25;
    return lahiriAtJ2000Deg + precessionArcsecPerYear * years / 3600.0;
  }

  /// Sidereal longitude in degrees [0, 360) for a tropical longitude in degrees.
  static double siderealDeg(double tropicalDeg, double jde) => normDeg(tropicalDeg - lahiriDeg(jde));
}
