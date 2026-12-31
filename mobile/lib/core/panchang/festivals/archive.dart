import 'dart:convert';

import '../daily.dart';
import 'engine.dart';
import 'rules.dart';

/// Festival data stored as JSON, so calendar months load without calculating, and work offline.
///
/// A year archive (`assets/panchang/festivals_<place>_<year>.json`) is produced by tool/gen_panchang_data.dart.
/// It records a fingerprint of the rules it was made from. If the rules change, the fingerprint no longer matches
/// and the app calculates again instead of showing stale dates.
class FestivalArchive {
  FestivalArchive._();

  static const placeKey = 'hyderabad';

  static String assetPath(int year) => 'assets/panchang/festivals_${placeKey}_$year.json';

  /// Deterministic fingerprint of the festival rules. Changes whenever a rule's id, month, tithis, rashi,
  /// observance, Adhika flag or the list itself changes. Notes and verification flags do not affect it.
  static String rulesFingerprint([List<FestivalRule> rules = festivalRules]) {
    var h = 0;
    for (final r in rules) {
      final s = '${r.id}|${r.name}|${r.month}|${r.tithis}|${r.solarRashi}|${r.observance}|${r.allowAdhika}|${r.tradition}|${r.relativeTo}|${r.dayOffset}|${r.weekdayBefore}|${r.nakshatra}|';
      for (final u in s.codeUnits) {
        h = (h * 31 + u) & 0x3fffffff;
      }
    }
    return h.toRadixString(16);
  }

  /// Whole-year archive for the generator.
  static String encodeYear({
    required int year,
    required PanchangLocation location,
    List<FestivalRule> rules = festivalRules,
  }) {
    final occ = FestivalEngine.forYear(year: year, location: location, rules: rules);
    return const JsonEncoder.withIndent(' ').convert({
      'year': year,
      'place': placeKey,
      'rulesFingerprint': rulesFingerprint(rules),
      'occurrences': jsonDecode(encodeOccurrences(occ)),
    });
  }

  /// Occurrences in [raw] that fall in [year] and [month], or null when the archive is for other rules or year.
  static List<FestivalOccurrence>? monthFromYear(String raw, {required int year, required int month, List<FestivalRule> rules = festivalRules}) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    if (map['year'] != year || map['rulesFingerprint'] != rulesFingerprint(rules)) return null;
    return [
      for (final o in _fromList(map['occurrences'] as List<dynamic>, rules))
        if (o.civilDate.year == year && o.civilDate.month == month) o,
    ];
  }

  static String encodeOccurrences(List<FestivalOccurrence> list) => jsonEncode([
        for (final o in list)
          {
            'r': o.rule.id,
            'd': o.civilDate.millisecondsSinceEpoch,
            't': o.observanceTime.millisecondsSinceEpoch,
            'k': o.tithi,
            'm': o.monthName,
            'a': o.adhika,
            'x': o.kshaya,
            'g': o.ambiguous,
          },
      ]);

  static List<FestivalOccurrence> decodeOccurrences(String raw, {List<FestivalRule> rules = festivalRules}) =>
      _fromList(jsonDecode(raw) as List<dynamic>, rules);

  static List<FestivalOccurrence> _fromList(List<dynamic> items, List<FestivalRule> rules) {
    final byId = {for (final r in rules) r.id: r};
    final out = <FestivalOccurrence>[];
    for (final e in items) {
      final m = e as Map<String, dynamic>;
      final rule = byId[m['r']];
      if (rule == null) continue;
      out.add(FestivalOccurrence(
        rule: rule,
        civilDate: DateTime.fromMillisecondsSinceEpoch(m['d'] as int, isUtc: true),
        observanceTime: DateTime.fromMillisecondsSinceEpoch(m['t'] as int, isUtc: true),
        tithi: m['k'] as int,
        monthName: m['m'] as String,
        adhika: m['a'] as bool,
        kshaya: m['x'] as bool,
        ambiguous: m['g'] as bool,
      ));
    }
    return out;
  }
}
