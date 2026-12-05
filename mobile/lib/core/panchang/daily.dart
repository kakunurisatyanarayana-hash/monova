import 'astro/rise_set.dart';
import 'astro/time_scale.dart';
import 'elements.dart';
import 'intervals.dart';
import 'muhurta.dart';

/// Where the Panchang is calculated. [utcOffset] is the local offset from UTC on that date (it includes daylight saving).
class PanchangLocation {
  const PanchangLocation({required this.name, required this.latDeg, required this.lonDeg, required this.utcOffset});

  final String name;
  final double latDeg;
  final double lonDeg;
  final Duration utcOffset;
}

/// One Panchang element with its name, for display.
class ElementPeriod {
  const ElementPeriod({required this.index, required this.name, required this.start, required this.end, this.paksha});

  final int index;
  final String name;
  final DateTime start;
  final DateTime end;

  /// "Shukla" or "Krishna" for tithis; null for other elements.
  final String? paksha;
}

/// The complete Panchang for one civil day at one location. All times are UTC; convert them for display.
class DailyPanchang {
  const DailyPanchang({
    required this.localDate,
    required this.location,
    required this.vara,
    required this.sunrise,
    required this.sunset,
    required this.nextSunrise,
    required this.moonrise,
    required this.moonset,
    required this.tithis,
    required this.nakshatras,
    required this.yogas,
    required this.karanas,
    required this.sunRashi,
    required this.moonRashi,
    required this.moonIllumination,
    required this.moonWaxing,
    required this.muhurtas,
  });

  /// The civil date (year, month, day) the Panchang is for.
  final DateTime localDate;
  final PanchangLocation location;

  /// Weekday name (Vara), taken at sunrise.
  final String vara;

  final DateTime sunrise;
  final DateTime sunset;

  /// Sunrise that ends this Hindu day.
  final DateTime nextSunrise;

  /// Null when the Moon does not rise or set on this civil day.
  final DateTime? moonrise;
  final DateTime? moonset;

  /// Elements active during this Hindu day (from sunrise to the next sunrise). The first period of each list may
  /// have started before sunrise; its start is the true start.
  final List<ElementPeriod> tithis;
  final List<ElementPeriod> nakshatras;
  final List<ElementPeriod> yogas;
  final List<ElementPeriod> karanas;

  /// Rashi indexes 0–11 at sunrise.
  final int sunRashi;
  final int moonRashi;

  /// Moon's illuminated fraction at sunrise (0–1) and whether the Moon is waxing.
  final double moonIllumination;
  final bool moonWaxing;

  final Map<String, Muhurta> muhurtas;

  /// The tithi that prevails at sunrise (the one that starts the day's list).
  ElementPeriod get tithiAtSunrise => tithis.firstWhere((p) => p.end.isAfter(sunrise));
}

/// Calculates the Panchang for a civil date and location, using the astronomy engine in astro/.
class PanchangCalculator {
  PanchangCalculator._();

  static const _lookbackDays = 1.0;

  /// Returns the Panchang for [date] (its year, month and day are used; the time is ignored).
  /// Returns null when the Sun does not rise on that date (polar regions).
  static DailyPanchang? forDate(DateTime date, PanchangLocation loc) {
    final localMidnight = DateTime.utc(date.year, date.month, date.day).subtract(loc.utcOffset);
    final today = RiseSet.sun(startUtc: localMidnight, latDeg: loc.latDeg, lonDeg: loc.lonDeg);
    final sunrise = _first(today, rising: true);
    final sunset = _first(today, rising: false);
    if (sunrise == null || sunset == null) return null;

    final tomorrow = RiseSet.sun(startUtc: localMidnight.add(const Duration(days: 1)), latDeg: loc.latDeg, lonDeg: loc.lonDeg);
    final nextSunrise = _first(tomorrow, rising: true);
    if (nextSunrise == null) return null;

    final moonEvents = RiseSet.moon(startUtc: localMidnight, latDeg: loc.latDeg, lonDeg: loc.lonDeg);
    final moonrise = _first(moonEvents, rising: true);
    final moonset = _first(moonEvents, rising: false);

    final jdeFrom = julianEphemerisDay(sunrise.subtract(Duration(minutes: (_lookbackDays * 1440).round())));
    final jdeTo = julianEphemerisDay(nextSunrise);
    final jdeSunrise = julianEphemerisDay(sunrise);

    List<ElementPeriod> periods(List<ElementSpan> spans, String Function(int) nameOf, {bool tithi = false}) {
      return [
        for (final s in spans)
          if (s.end.isAfter(sunrise) && s.start.isBefore(nextSunrise))
            ElementPeriod(
              index: s.index,
              name: nameOf(s.index),
              start: s.start,
              end: s.end,
              paksha: tithi ? Elements.paksha(s.index) : null,
            ),
      ];
    }

    final tithiSpans = spansBetween(
      (jde) => Elements.tithi(jde),
      jdeFrom,
      jdeTo,
    );
    final tithis = periods(tithiSpans, (i) => Elements.tithiName(i), tithi: true);
    final nakshatras = periods(spansBetween((jde) => Elements.nakshatra(jde), jdeFrom, jdeTo), (i) => Elements.nakshatraNames[i]);
    final yogas = periods(spansBetween((jde) => Elements.yoga(jde), jdeFrom, jdeTo), (i) => Elements.yogaNames[i]);
    final karanas = periods(spansBetween((jde) => Elements.karana(jde), jdeFrom, jdeTo), Elements.karanaName);

    final localWeekday = DateTime.utc(date.year, date.month, date.day).weekday % 7; // Sunday is 0
    final phase = Elements.moonPhase(jdeSunrise);

    return DailyPanchang(
      localDate: DateTime.utc(date.year, date.month, date.day),
      location: loc,
      vara: Elements.varaNames[localWeekday],
      sunrise: sunrise,
      sunset: sunset,
      nextSunrise: nextSunrise,
      moonrise: moonrise,
      moonset: moonset,
      tithis: tithis,
      nakshatras: nakshatras,
      yogas: yogas,
      karanas: karanas,
      sunRashi: Elements.sunRashi(jdeSunrise),
      moonRashi: Elements.moonRashi(jdeSunrise),
      moonIllumination: phase.fraction,
      moonWaxing: phase.waxing,
      muhurtas: Muhurtas.forDay(sunrise: sunrise, sunset: sunset, weekday: localWeekday),
    );
  }

  static DateTime? _first(List<RiseSetEvent> events, {required bool rising}) {
    for (final e in events) {
      if (e.rising == rising) return e.time;
    }
    return null;
  }
}
