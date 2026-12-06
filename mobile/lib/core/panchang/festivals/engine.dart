import '../astro/rise_set.dart';
import '../astro/time_scale.dart';
import '../calendar.dart';
import '../daily.dart';
import '../elements.dart';
import '../intervals.dart';
import 'rules.dart';

/// One festival day found for a rule.
class FestivalOccurrence {
  const FestivalOccurrence({
    required this.rule,
    required this.civilDate,
    required this.observanceTime,
    required this.tithi,
    required this.monthName,
    required this.adhika,
    required this.kshaya,
    required this.ambiguous,
  });

  final FestivalRule rule;

  /// The civil date the Hindu day belongs to, stored as UTC midnight of that date.
  final DateTime civilDate;

  /// The instant the observance is taken (UTC).
  final DateTime observanceTime;

  /// Tithi 1–30 at the observance instant; 0 for solar festivals.
  final int tithi;

  /// Amanta month name at the observance instant.
  final String monthName;
  final bool adhika;
  final bool kshaya;

  /// True when two consecutive days both fit and the tie-break could not choose one.
  final bool ambiguous;
}

/// Finds the civil dates on which festival rules fall in a year, from the astronomy.
///
/// For each Hindu day (sunrise to the next sunrise):
///   1. Compute the instant for each [Observance] kind.
///   2. Read the tithi and the Amanta month at that instant.
///   3. A rule matches when the tithi, month and Adhika flag fit.
/// When one tithi covers two consecutive days at the observance time, the day whose sunrise tithi matches is
/// preferred. If that still does not settle it, every candidate is returned, flagged [FestivalOccurrence.ambiguous].
///
/// No festival date is stored. Results stay unverified until P9 compares them with printed Panchangams.
class FestivalEngine {
  FestivalEngine._();

  /// Pradosh is taken 1 hour 12 minutes after sunset.
  static const pradoshOffset = Duration(minutes: 72);

  /// Aparahna is taken three fifths of the way from sunrise to sunset.
  static const aparahnaFraction = 0.6;

  static const _marginDays = 60;

  /// Festival occurrences in the civil [year] at [location], for the given [rules].
  static List<FestivalOccurrence> forYear({
    required int year,
    required PanchangLocation location,
    List<FestivalRule> rules = festivalRules,
  }) =>
      forRange(from: DateTime.utc(year, 1, 1), to: DateTime.utc(year + 1, 1, 1), location: location, rules: rules);

  /// Festival occurrences for civil dates from [from] (inclusive) to [to] (exclusive). Both are UTC midnight.
  /// Scanning a month is about a twelfth of the work of a year, which is what the calendar screen uses.
  static List<FestivalOccurrence> forRange({
    required DateTime from,
    required DateTime to,
    required PanchangLocation location,
    List<FestivalRule> rules = festivalRules,
  }) {
    final first = DateTime.utc(from.year, from.month, from.day);
    final next = DateTime.utc(to.year, to.month, to.day);
    final dayCount = next.difference(first).inDays;
    // Moonrise is only needed by rules that observe it, so the Moon is skipped otherwise.
    final needMoon = rules.any((r) => r.observance == Observance.moonrise);

    final dayTimes = [
      for (var k = 0; k <= dayCount; k++) _dayTimes(first.add(Duration(days: k)), location, needMoon),
    ];

    // Months and sankrantis are scanned once, with a margin so every instant in the year is covered.
    final jdeFrom = julianEphemerisDay(first.subtract(const Duration(days: _marginDays)));
    final jdeTo = julianEphemerisDay(next.add(const Duration(days: _marginDays)));
    final sankrantis = HinduCalendar.sankrantisBetween(jdeFrom, jdeTo);
    final months = HinduCalendar.classify(HinduCalendar.newMoonsBetween(jdeFrom, jdeTo), sankrantis);

    final days = <_HinduDay?>[
      for (var k = 0; k < dayCount; k++) _buildDay(dayTimes[k], dayTimes[k + 1], months),
    ];

    final out = <FestivalOccurrence>[];
    for (final rule in rules) {
      if (rule.relativeTo != null) continue;
      if (rule.nakshatra != null) {
        out.addAll(_nakshatra(rule, sankrantis, days, months));
        continue;
      }
      if (rule.solarRashi != null) {
        out.addAll(_solar(rule, sankrantis, days, months));
      } else {
        final found = _lunar(rule, days);
        out.addAll(found);
        out.addAll(_skippedTithi(rule, days, months, found));
      }
    }
    // Festivals fixed relative to another (for example Bhogi, the day before Makar Sankranti) follow their anchor.
    for (final rule in rules) {
      if (rule.relativeTo == null) continue;
      out.addAll(_relative(rule, out));
    }
    out.sort((a, b) {
      final c = a.civilDate.compareTo(b.civilDate);
      return c != 0 ? c : a.observanceTime.compareTo(b.observanceTime);
    });
    return out;
  }

  /// Groups occurrences by rule id.
  static Map<String, List<FestivalOccurrence>> byRuleId(List<FestivalOccurrence> occurrences) {
    final m = <String, List<FestivalOccurrence>>{};
    for (final o in occurrences) {
      (m[o.rule.id] ??= []).add(o);
    }
    return m;
  }

  static _DayTimes _dayTimes(DateTime civil, PanchangLocation loc, bool withMoon) {
    final localMidnight = civil.subtract(loc.utcOffset);
    final sun = RiseSet.sun(startUtc: localMidnight, latDeg: loc.latDeg, lonDeg: loc.lonDeg);
    final moon = withMoon ? RiseSet.moon(startUtc: localMidnight, latDeg: loc.latDeg, lonDeg: loc.lonDeg) : const <RiseSetEvent>[];
    return _DayTimes(
      civil: civil,
      sunrise: _firstEvent(sun, rising: true),
      sunset: _firstEvent(sun, rising: false),
      moonrises: [for (final e in moon) if (e.rising) e.time],
    );
  }

  static DateTime? _firstEvent(List<RiseSetEvent> events, {required bool rising}) {
    for (final e in events) {
      if (e.rising == rising) return e.time;
    }
    return null;
  }

  static _HinduDay? _buildDay(_DayTimes a, _DayTimes b, List<LunarMonth> months) {
    final sunrise = a.sunrise;
    final sunset = a.sunset;
    final nextSunrise = b.sunrise;
    if (sunrise == null || sunset == null || nextSunrise == null) return null; // polar day or night

    final moonrise = _firstIn([...a.moonrises, ...b.moonrises], sunrise, nextSunrise);
    final day = sunset.difference(sunrise);
    final night = nextSunrise.difference(sunset);
    final instants = <Observance, DateTime?>{
      Observance.sunrise: sunrise,
      Observance.madhyahna: sunrise.add(_fraction(day, 0.5)),
      Observance.aparahna: sunrise.add(_fraction(day, aparahnaFraction)),
      Observance.pradosh: sunset.add(pradoshOffset),
      Observance.nishita: sunset.add(_fraction(night, 0.5)),
      Observance.moonrise: moonrise,
    };
    final observances = <Observance, _Observed?>{
      for (final e in instants.entries) e.key: e.value == null ? null : _observed(e.value!, months),
    };
    return _HinduDay(civil: a.civil, sunrise: sunrise, nextSunrise: nextSunrise, observances: observances);
  }

  static _Observed _observed(DateTime instant, List<LunarMonth> months) {
    final jde = julianEphemerisDay(instant);
    return _Observed(instant: instant, tithi: Elements.tithi(jde), month: HinduCalendar.monthAt(months, jde));
  }

  static Duration _fraction(Duration d, double f) => Duration(microseconds: (d.inMicroseconds * f).round());

  static DateTime? _firstIn(List<DateTime> times, DateTime from, DateTime to) {
    DateTime? best;
    for (final t in times) {
      if (!t.isBefore(from) && t.isBefore(to) && (best == null || t.isBefore(best))) best = t;
    }
    return best;
  }

  static List<FestivalOccurrence> _lunar(FestivalRule rule, List<_HinduDay?> days) {
    final cands = <_Candidate>[];
    for (var i = 0; i < days.length; i++) {
      final d = days[i];
      final o = d?.observances[rule.observance];
      if (d == null || o == null) continue;
      if (!rule.tithis.contains(o.tithi)) continue;
      if (rule.month != null && o.month.name != rule.month) continue;
      if (o.month.adhika && !rule.allowAdhika) continue;
      cands.add(_Candidate(i, o));
    }

    // Consecutive candidates with the same tithi and month are one tithi occurrence.
    final groups = <List<_Candidate>>[];
    for (final c in cands) {
      if (groups.isNotEmpty) {
        final last = groups.last.last;
        if (c.index - last.index <= 2 &&
            c.observed.tithi == last.observed.tithi &&
            c.observed.month.startJde == last.observed.month.startJde) {
          groups.last.add(c);
          continue;
        }
      }
      groups.add([c]);
    }

    final out = <FestivalOccurrence>[];
    for (final g in groups) {
      // Prefer the day whose sunrise tithi matches the rule.
      final preferred = g.length == 1
          ? g
          : g.where((c) => rule.tithis.contains(days[c.index]!.sunriseTithi)).toList();
      final ambiguous = g.length > 1 && preferred.length != 1;
      for (final c in (ambiguous ? g : preferred)) {
        final d = days[c.index]!;
        out.add(FestivalOccurrence(
          rule: rule,
          civilDate: d.civil,
          observanceTime: c.observed.instant,
          tithi: c.observed.tithi,
          monthName: c.observed.month.name,
          adhika: c.observed.month.adhika,
          kshaya: c.observed.month.kshaya,
          ambiguous: ambiguous,
        ));
      }
    }
    return out;
  }

  /// A lunar day can be skipped at the rule's observance instant: it starts and ends between two sunrises (Ugadi 2026),
  /// or between two midnights (Janmashtami 2026). For each lunar month with no match for one of the rule's tithis,
  /// the rule goes on the day that holds that tithi. Sunrise rules take the first such day; midnight rules take the last.
  static List<FestivalOccurrence> _skippedTithi(
    FestivalRule rule,
    List<_HinduDay?> days,
    List<LunarMonth> months,
    List<FestivalOccurrence> found,
  ) {
    final out = <FestivalOccurrence>[];
    for (final m in months) {
      if (m.adhika && !rule.allowAdhika) continue;
      if (rule.month != null && m.name != rule.month) continue;
      for (final t in rule.tithis) {
        final matched = found.any((o) =>
            o.rule.id == rule.id &&
            o.tithi == t &&
            HinduCalendar.monthAt(months, julianEphemerisDay(o.observanceTime)).startJde == m.startJde);
        if (matched) continue;
        final holds = <(_HinduDay, DateTime)>[];
        for (final d in days) {
          if (d == null) continue;
          final at = _tithiWithin(d.sunrise, d.nextSunrise, t);
          // The tithi itself must fall in this month: a day can straddle the new moon.
          if (at == null) continue;
          final atJde = julianEphemerisDay(at);
          if (atJde < m.startJde || atJde >= m.endJde) continue;
          holds.add((d, at));
        }
        if (holds.isEmpty) continue;
        final pick = rule.observance == Observance.nishita ? holds.last : holds.first;
        out.add(FestivalOccurrence(
          rule: rule,
          civilDate: pick.$1.civil,
          observanceTime: pick.$2,
          tithi: t,
          monthName: m.name,
          adhika: m.adhika,
          kshaya: m.kshaya,
          ambiguous: false,
        ));
      }
    }
    return out;
  }

  /// The first instant in [from, to) when the tithi is [t] (sampled every 1/48 of the span), or null if it does not occur.
  static DateTime? _tithiWithin(DateTime from, DateTime to, int t) {
    final span = to.difference(from).inMicroseconds;
    const steps = 48;
    for (var k = 0; k <= steps; k++) {
      final at = from.add(Duration(microseconds: (span * k / steps).round()));
      if (Elements.tithi(julianEphemerisDay(at)) == t) return at;
    }
    return null;
  }

  /// Occurrences of [rule]: one for each found occurrence of its anchor, moved by [FestivalRule.dayOffset] days.
  static List<FestivalOccurrence> _relative(FestivalRule rule, List<FestivalOccurrence> found) {
    final out = <FestivalOccurrence>[];
    for (final anchor in found) {
      if (anchor.rule.id != rule.relativeTo) continue;
      var back = rule.dayOffset;
      if (rule.weekdayBefore != null) {
        // The latest given weekday strictly before the anchor (1 Monday to 7 Sunday).
        back = -((anchor.civilDate.weekday - rule.weekdayBefore!) % 7);
        if (back == 0) back = -7;
      }
      final moved = anchor.civilDate.add(Duration(days: back));
      out.add(FestivalOccurrence(
        rule: rule,
        civilDate: DateTime.utc(moved.year, moved.month, moved.day),
        observanceTime: anchor.observanceTime.add(Duration(days: back)),
        tithi: 0,
        monthName: anchor.monthName,
        adhika: anchor.adhika,
        kshaya: anchor.kshaya,
        ambiguous: false,
      ));
    }
    return out;
  }

  /// Days on which [rule]'s star (nakshatra) is in force at sunrise, while the Sun is in the rule's rashi.
  static List<FestivalOccurrence> _nakshatra(
    FestivalRule rule,
    List<Sankranti> sankrantis,
    List<_HinduDay?> days,
    List<LunarMonth> months,
  ) {
    final out = <FestivalOccurrence>[];
    for (final d in days) {
      if (d == null) continue;
      if (Elements.nakshatra(d.sunriseJde) != rule.nakshatra) continue;
      // The solar month in force at sunrise is set by the latest sankranti before it.
      Sankranti? current;
      for (final s in sankrantis) {
        if (s.jde <= d.sunriseJde) current = s;
      }
      if (current == null || current.rashi != rule.solarRashi) continue;
      final m = HinduCalendar.monthAt(months, d.sunriseJde);
      out.add(FestivalOccurrence(
        rule: rule,
        civilDate: d.civil,
        observanceTime: d.sunrise,
        tithi: 0,
        monthName: m.name,
        adhika: m.adhika,
        kshaya: m.kshaya,
        ambiguous: false,
      ));
    }
    return out;
  }

  static List<FestivalOccurrence> _solar(
    FestivalRule rule,
    List<Sankranti> sankrantis,
    List<_HinduDay?> days,
    List<LunarMonth> months,
  ) {
    final out = <FestivalOccurrence>[];
    for (final s in sankrantis) {
      if (s.rashi != rule.solarRashi) continue;
      for (final d in days) {
        if (d == null) continue;
        // The Hindu day whose sunrise-to-sunrise period holds the entry.
        if (s.jde >= d.sunriseJde && s.jde < d.nextSunriseJde) {
          final m = HinduCalendar.monthAt(months, s.jde);
          out.add(FestivalOccurrence(
            rule: rule,
            civilDate: d.civil,
            observanceTime: utcFromJde(s.jde),
            tithi: 0,
            monthName: m.name,
            adhika: m.adhika,
            kshaya: m.kshaya,
            ambiguous: false,
          ));
        }
      }
    }
    return out;
  }
}

class _DayTimes {
  const _DayTimes({required this.civil, required this.sunrise, required this.sunset, required this.moonrises});

  final DateTime civil;
  final DateTime? sunrise;
  final DateTime? sunset;
  final List<DateTime> moonrises;
}

class _HinduDay {
  _HinduDay({required this.civil, required this.sunrise, required this.nextSunrise, required this.observances})
      : sunriseJde = julianEphemerisDay(sunrise),
        nextSunriseJde = julianEphemerisDay(nextSunrise);

  final DateTime civil;
  final DateTime sunrise;
  final DateTime nextSunrise;
  final double sunriseJde;
  final double nextSunriseJde;
  final Map<Observance, _Observed?> observances;

  int get sunriseTithi => observances[Observance.sunrise]!.tithi;
}

class _Observed {
  const _Observed({required this.instant, required this.tithi, required this.month});

  final DateTime instant;
  final int tithi;
  final LunarMonth month;
}

class _Candidate {
  const _Candidate(this.index, this.observed);

  final int index;
  final _Observed observed;
}
