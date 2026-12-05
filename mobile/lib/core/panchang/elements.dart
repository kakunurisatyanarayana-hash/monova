import 'dart:math' as math;

import 'astro/ayanamsa.dart';
import 'astro/moon.dart';
import 'astro/sun.dart';
import 'astro/time_scale.dart';

/// The five Panchang elements as functions of time, and their names.
///
/// Definitions (Drik Ganita convention):
///   Tithi:     the Moon–Sun elongation D (tropical) in 12° steps. Tithi 1–15 is Shukla, 16–30 is Krishna.
///   Nakshatra: the Moon's sidereal longitude in steps of 13°20′.
///   Yoga:      the sum of the sidereal longitudes of the Sun and Moon, in steps of 13°20′.
///   Karana:    half a tithi, that is the elongation in 6° steps (60 karanas in a lunar month).
///   Rashi:     the sidereal longitude in 30° steps.
class Elements {
  Elements._();

  static const tithiNames = [
    'Pratipada', 'Dwitiya', 'Tritiya', 'Chaturthi', 'Panchami', 'Shashthi', 'Saptami', 'Ashtami',
    'Navami', 'Dashami', 'Ekadashi', 'Dwadashi', 'Trayodashi', 'Chaturdashi', 'Purnima',
    'Amavasya',
  ];

  static const nakshatraNames = [
    'Ashwini', 'Bharani', 'Krittika', 'Rohini', 'Mrigashira', 'Ardra', 'Punarvasu', 'Pushya', 'Ashlesha',
    'Magha', 'Purva Phalguni', 'Uttara Phalguni', 'Hasta', 'Chitra', 'Swati', 'Vishakha', 'Anuradha',
    'Jyeshtha', 'Mula', 'Purva Ashadha', 'Uttara Ashadha', 'Shravana', 'Dhanishta', 'Shatabhisha',
    'Purva Bhadrapada', 'Uttara Bhadrapada', 'Revati',
  ];

  static const yogaNames = [
    'Vishkumbha', 'Priti', 'Ayushman', 'Saubhagya', 'Shobhana', 'Atiganda', 'Sukarma', 'Dhriti', 'Shula',
    'Ganda', 'Vriddhi', 'Dhruva', 'Vyaghata', 'Harshana', 'Vajra', 'Siddhi', 'Vyatipata', 'Variyan',
    'Parigha', 'Shiva', 'Siddha', 'Sadhya', 'Shubha', 'Shukla', 'Brahma', 'Indra', 'Vaidhriti',
  ];

  static const rashiNames = [
    'Mesha', 'Vrishabha', 'Mithuna', 'Karka', 'Simha', 'Kanya', 'Tula', 'Vrischika', 'Dhanu', 'Makara',
    'Kumbha', 'Meena',
  ];

  static const _movableKaranas = ['Bava', 'Balava', 'Kaulava', 'Taitila', 'Gara', 'Vanija', 'Vishti'];
  static const _fixedKaranas = ['Shakuni', 'Chatushpada', 'Naga'];

  /// Karana names by half-tithi index 0–59. Index 0 is Kimstughna, 1–56 are the seven movable karanas
  /// repeated eight times, and 57–59 are the three fixed karanas at the end of the lunar month.
  static String karanaName(int index) {
    if (index == 0) return 'Kimstughna';
    if (index >= 57) return _fixedKaranas[index - 57];
    return _movableKaranas[(index - 1) % 7];
  }

  static const varaNames = ['Ravivara', 'Somavara', 'Mangalavara', 'Budhavara', 'Guruvara', 'Shukravara', 'Shanivara'];

  static const _step27 = 360.0 / 27.0;

  /// Tropical elongation of the Moon from the Sun, degrees in [0, 360).
  static double elongationDeg(double jde) {
    final moon = Moon.apparent(jde).lon * radToDeg;
    final sun = Sun.apparent(jde).lon * radToDeg;
    return normDeg(moon - sun);
  }

  /// Tithi number 1–30 at [jde].
  static int tithi(double jde) => (elongationDeg(jde) / 12.0).floor().clamp(0, 29) + 1;

  /// Karana index 0–59 at [jde].
  static int karana(double jde) => (elongationDeg(jde) / 6.0).floor().clamp(0, 59);

  static double siderealSunDeg(double jde) => Ayanamsa.siderealDeg(Sun.apparent(jde).lon * radToDeg, jde);

  static double siderealMoonDeg(double jde) => Ayanamsa.siderealDeg(Moon.apparent(jde).lon * radToDeg, jde);

  /// Nakshatra index 0–26 at [jde].
  static int nakshatra(double jde) => (siderealMoonDeg(jde) / _step27).floor().clamp(0, 26);

  /// Yoga index 0–26 at [jde].
  static int yoga(double jde) => (normDeg(siderealSunDeg(jde) + siderealMoonDeg(jde)) / _step27).floor().clamp(0, 26);

  /// Rashi index 0–11 of the Sun at [jde].
  static int sunRashi(double jde) => (siderealSunDeg(jde) / 30.0).floor().clamp(0, 11);

  /// Rashi index 0–11 of the Moon at [jde].
  static int moonRashi(double jde) => (siderealMoonDeg(jde) / 30.0).floor().clamp(0, 11);

  /// Paksha for a tithi number 1–30.
  static String paksha(int tithiNumber) => tithiNumber <= 15 ? 'Shukla' : 'Krishna';

  /// Name of a tithi, for example "Shukla Dwitiya", "Purnima" or "Amavasya".
  static String tithiName(int tithiNumber) {
    if (tithiNumber == 15) return 'Purnima';
    if (tithiNumber == 30) return 'Amavasya';
    final base = tithiNumber <= 15 ? tithiNumber : tithiNumber - 15;
    return '${paksha(tithiNumber)} ${tithiNames[base - 1]}';
  }

  /// The Moon's illuminated fraction (0 to 1) and whether it is waxing, at [jde].
  static ({double fraction, bool waxing}) moonPhase(double jde) {
    final elong = elongationDeg(jde);
    final fraction = (1 - math.cos(elong * degToRad)) / 2;
    return (fraction: fraction, waxing: elong < 180);
  }
}
