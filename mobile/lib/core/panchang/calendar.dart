import 'astro/time_scale.dart';
import 'daily.dart';
import 'elements.dart';
import 'intervals.dart';

/// The Hindu lunar calendar: months, Adhika and Kshaya months, Samvat years, Amanta and Purnimanta names.
///
/// Rules (standard, see the architecture document section 5.3):
///   A lunar month runs from one new moon (Amavasya) to the next: the Amanta month.
///   The month is named for the sankranti (the Sun entering a sidereal rashi) that falls inside it:
///     Mesha → Chaitra, Vrishabha → Vaishakha, … , Meena → Phalguna.
///   A month with no sankranti is Adhika. It is called "Adhika" followed by the name of the next month.
///   A month with two sankrantis is Kshaya. Its naming convention is marked unverified until checked (P9).
///   The Hindu year starts at Chaitra Shukla pratipada (the normal Chaitra month).
///   Vikram Samvat = Gregorian year of that new year + 57; Shaka Samvat = Gregorian year − 78.
///   Purnimanta: Shukla days keep the Amanta name; Krishna days take the name of the following Amanta month.
class HinduCalendar {
  HinduCalendar._();

  static const monthNames = [
    'Chaitra', 'Vaishakha', 'Jyeshtha', 'Ashadha', 'Shravana', 'Bhadrapada',
    'Ashvina', 'Kartika', 'Margashirsha', 'Pausha', 'Magha', 'Phalguna',
  ];

  /// Sankranti: the Sun entering a sidereal rashi.
  static List<Sankranti> sankrantisBetween(double jdeStart, double jdeEnd) {
    const step = 1.0; // the Sun moves about 1° a day, so a rashi is never skipped in a day
    final out = <Sankranti>[];
    var prevRashi = Elements.sunRashi(jdeStart);
    var t = jdeStart;
    while (t < jdeEnd) {
      final next = (t + step) < jdeEnd ? t + step : jdeEnd;
      final r = Elements.sunRashi(next);
      if (r != prevRashi) {
        // Bisect for the entry instant.
        var lo = t, hi = next;
        while (hi - lo > 1.0 / 86400.0) {
          final mid = 0.5 * (lo + hi);
          if (Elements.sunRashi(mid) == prevRashi) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        out.add(Sankranti(jde: hi, rashi: r));
        prevRashi = r;
      }
      t = next;
    }
    return out;
  }

  /// New moons (Amavasya instants): the Moon–Sun elongation passing through 0° from below.
  static List<double> newMoonsBetween(double jdeStart, double jdeEnd) {
    double signed(double jde) {
      final e = Elements.elongationDeg(jde);
      return e > 180 ? e - 360 : e;
    }

    const step = 1.0; // the relative speed is at most about 15° a day, so one crossing per day at most
    final out = <double>[];
    var t = jdeStart;
    var prev = signed(t);
    while (t < jdeEnd) {
      final next = (t + step) < jdeEnd ? t + step : jdeEnd;
      final v = signed(next);
      if (prev < 0 && v >= 0) {
        var lo = t, hi = next;
        while (hi - lo > 1.0 / 86400.0) {
          final mid = 0.5 * (lo + hi);
          if (signed(mid) < 0) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        out.add(hi);
      }
      prev = v;
      t = next;
    }
    return out;
  }

  /// Builds the Amanta months between consecutive new moons in [newMoons], using the sankrantis in [sankrantis].
  static List<LunarMonth> classify(List<double> newMoons, List<Sankranti> sankrantis) {
    final months = <LunarMonth>[];
    for (var i = 0; i + 1 < newMoons.length; i++) {
      final start = newMoons[i], end = newMoons[i + 1];
      final inside = [for (final s in sankrantis) if (s.jde >= start && s.jde < end) s];
      months.add(LunarMonth(
        startJde: start,
        endJde: end,
        sankrantiRashis: [for (final s in inside) s.rashi],
        name: '',
        adhika: false,
        kshaya: false,
      ));
    }
    // Name the months. An Adhika month takes the name of the month that follows it.
    final named = <LunarMonth>[];
    for (var i = 0; i < months.length; i++) {
      final m = months[i];
      if (m.sankrantiRashis.length == 1) {
        named.add(m.withName(monthNames[m.sankrantiRashis.first], adhika: false, kshaya: false));
      } else if (m.sankrantiRashis.length >= 2) {
        // Kshaya: naming convention to be verified (see P9). Named for the first sankranti for now.
        named.add(m.withName(monthNames[m.sankrantiRashis.first], adhika: false, kshaya: true));
      } else {
        String? nextName;
        for (var j = i + 1; j < months.length; j++) {
          if (months[j].sankrantiRashis.isNotEmpty) {
            nextName = monthNames[months[j].sankrantiRashis.first];
            break;
          }
        }
        named.add(m.withName(nextName ?? '', adhika: true, kshaya: false));
      }
    }
    return named;
  }

  /// Calendar months that cover [jde] (the Amanta month and the Purnimanta view of it).
  static LunarMonth monthAt(List<LunarMonth> months, double jde) {
    for (final m in months) {
      if (jde >= m.startJde && jde < m.endJde) return m;
    }
    throw StateError('No lunar month covers this instant. Widen the calendar range.');
  }

  /// The Hindu date of a Panchang day: its Amanta month, paksha, tithi and year.
  static HinduDate dateOf(DailyPanchang p, PanchangLocation loc) {
    final sunrise = julianEphemerisDay(p.sunrise);
    final lookFrom = sunrise - 420;
    final lookTo = sunrise + 60;
    final newMoons = newMoonsBetween(lookFrom, lookTo);
    final sankrantis = sankrantisBetween(lookFrom, lookTo);
    final months = classify(newMoons, sankrantis);
    final month = monthAt(months, sunrise);

    final tithi = p.tithiAtSunrise.index;
    final purnimanta = purnimantaNameFor(month, tithi);

    // Samvat: the latest normal Chaitra month that started on or before this day.
    final chaitra = months.lastWhere(
      (m) => !m.adhika && m.name == 'Chaitra' && m.startJde <= sunrise,
      orElse: () => throw StateError('No Chaitra month in range'),
    );
    final newYearUtc = utcFromJde(chaitra.startJde);
    final newYearGregorian = newYearUtc.add(loc.utcOffset).year;
    return HinduDate(
      amantaName: month.adhika ? 'Adhika ${month.name}' : (month.kshaya ? 'Kshaya ${month.name}' : month.name),
      purnimantaName: purnimanta,
      adhika: month.adhika,
      kshaya: month.kshaya,
      paksha: Elements.paksha(tithi),
      tithi: tithi,
      vikramSamvat: newYearGregorian + 57,
      shakaSamvat: newYearGregorian - 78,
    );
  }

  /// Purnimanta name: Shukla paksha days keep the Amanta name; Krishna paksha days take the next month's name.
  static String purnimantaNameFor(LunarMonth m, int tithi) {
    if (m.adhika) return 'Adhika ${m.name}';
    if (tithi <= 15) return m.name;
    final i = monthNames.indexOf(m.name);
    if (i < 0) return m.name;
    return monthNames[(i + 1) % 12];
  }
}

/// The Sun's entry into a rashi.
class Sankranti {
  const Sankranti({required this.jde, required this.rashi});

  final double jde;

  /// Rashi index 0–11 (0 is Mesha).
  final int rashi;
}

/// A lunar (Amanta) month between two consecutive new moons.
class LunarMonth {
  const LunarMonth({
    required this.startJde,
    required this.endJde,
    required this.sankrantiRashis,
    required this.name,
    required this.adhika,
    required this.kshaya,
  });

  final double startJde;
  final double endJde;
  final List<int> sankrantiRashis;

  /// The month's name (for example "Chaitra"). For an Adhika month, the name of the month that follows it.
  final String name;
  final bool adhika;
  final bool kshaya;

  LunarMonth withName(String n, {required bool adhika, required bool kshaya}) => LunarMonth(
        startJde: startJde,
        endJde: endJde,
        sankrantiRashis: sankrantiRashis,
        name: n,
        adhika: adhika,
        kshaya: kshaya,
      );
}

/// The Hindu date of one day.
class HinduDate {
  const HinduDate({
    required this.amantaName,
    required this.purnimantaName,
    required this.adhika,
    required this.kshaya,
    required this.paksha,
    required this.tithi,
    required this.vikramSamvat,
    required this.shakaSamvat,
  });

  /// Name in the Amanta system, for example "Chaitra" or "Adhika Shravana".
  final String amantaName;

  /// Name in the Purnimanta system.
  final String purnimantaName;

  final bool adhika;
  final bool kshaya;

  /// "Shukla" or "Krishna".
  final String paksha;

  /// Tithi 1–30 at sunrise.
  final int tithi;

  final int vikramSamvat;
  final int shakaSamvat;
}
