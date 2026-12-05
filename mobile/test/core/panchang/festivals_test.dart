import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/panchang/daily.dart';
import 'package:monova_app/core/panchang/festivals/engine.dart';
import 'package:monova_app/core/panchang/festivals/rules.dart';

const _hyderabad = PanchangLocation(name: 'Hyderabad', latDeg: 17.385, lonDeg: 78.4867, utcOffset: Duration(hours: 5, minutes: 30));

/// One full year, computed once for all tests in this file.
final _occ2024 = FestivalEngine.forYear(year: 2024, location: _hyderabad);

List<FestivalOccurrence> _of(String id) => [for (final o in _occ2024) if (o.rule.id == id) o];

/// Smoke test against a well-known date. The expected dates are from common almanac knowledge and are NOT yet
/// verified against a printed Panchangam (P9). The tolerance is one day.
void _expectNear(String id, DateTime expected) {
  final hits = _of(id);
  expect(hits, isNotEmpty, reason: '$id: no occurrence found in 2024');
  final got = hits.first.civilDate;
  expect(
    got.difference(expected).inDays.abs() <= 1,
    isTrue,
    reason: '$id: got $got, expected about $expected (±1 day, unverified)',
  );
}

void main() {
  group('festival rules catalogue', () {
    test('no rule is marked verified before P9 comparison', () {
      expect(festivalRules.every((r) => !r.verified), isTrue);
    });

    test('every rule has a tithi set or a solar rashi, and tithi numbers are 1–30', () {
      for (final r in festivalRules) {
        expect(r.tithis.isNotEmpty || r.solarRashi != null || r.relativeTo != null, isTrue, reason: r.id);
        for (final t in r.tithis) {
          expect(t >= 1 && t <= 30, isTrue, reason: '${r.id} tithi $t');
        }
      }
    });
  });

  group('Sankranti days', () {
    test('Bhogi is the day before and Kanuma the day after Makar Sankranti in 2024', () {
      final sankranti = _of('makar_sankranti');
      final bhogi = _of('bhogi');
      final kanuma = _of('kanuma');
      expect(sankranti, hasLength(1));
      expect(bhogi, hasLength(1));
      expect(kanuma, hasLength(1));
      expect(bhogi.single.civilDate, sankranti.single.civilDate.subtract(const Duration(days: 1)));
      expect(kanuma.single.civilDate, sankranti.single.civilDate.add(const Duration(days: 1)));
    });
  });

  group('engine invariants, 2024 at Hyderabad', () {
    test('every lunar occurrence has a tithi in its rule and a matching month', () {
      for (final o in _occ2024) {
        if (o.rule.solarRashi != null || o.rule.relativeTo != null) continue;
        expect(o.rule.tithis.contains(o.tithi), isTrue, reason: '${o.rule.id} tithi ${o.tithi}');
        if (o.rule.month != null) {
          expect(o.monthName, o.rule.month, reason: o.rule.id);
        }
        if (o.adhika) {
          expect(o.rule.allowAdhika, isTrue, reason: '${o.rule.id} fell in an Adhika month');
        }
      }
    });

    test('Makar Sankranti occurs exactly once a year, in Pausha', () {
      final hits = _of('makar_sankranti');
      expect(hits.length, 1);
      expect(hits.first.monthName, 'Pausha');
    });

    test('Ekadashi (two per month) gives about 24 occurrences a year', () {
      expect(_of('ekadashi').length, inInclusiveRange(22, 30));
    });

    test('occurrences are sorted by civil date', () {
      for (var i = 1; i < _occ2024.length; i++) {
        expect(_occ2024[i].civilDate.isBefore(_occ2024[i - 1].civilDate), isFalse);
      }
    }, timeout: const Timeout(Duration(minutes: 5)));
  });

  group('smoke tests against well-known dates (unverified, ±1 day)', () {
    test('Makar Sankranti 2024 ≈ 15 January', () => _expectNear('makar_sankranti', DateTime.utc(2024, 1, 15)));
    test('Maha Shivaratri 2024 ≈ 8 March', () => _expectNear('maha_shivaratri', DateTime.utc(2024, 3, 8)));
    test('Ugadi 2024 ≈ 9 April', () => _expectNear('ugadi', DateTime.utc(2024, 4, 9)));
    test('Sri Rama Navami 2024 ≈ 17 April', () => _expectNear('ram_navami', DateTime.utc(2024, 4, 17)));
    test('Krishna Janmashtami 2024 ≈ 26 August', () => _expectNear('janmashtami', DateTime.utc(2024, 8, 26)));
    test('Deepavali 2024 ≈ 1 November', () => _expectNear('deepavali', DateTime.utc(2024, 11, 1)));
  });

  group('2026 smoke tests against published dates (unverified, ±1 day)', () {
    final occ2026 = FestivalEngine.forYear(year: 2026, location: _hyderabad);
    void expectNear2026(String id, DateTime expected) {
      final hits = [for (final o in occ2026) if (o.rule.id == id) o];
      expect(hits, isNotEmpty, reason: '$id: no occurrence found in 2026');
      expect(hits.first.civilDate.difference(expected).inDays.abs() <= 1, isTrue,
          reason: '$id: got ${hits.first.civilDate}, expected about $expected');
    }

    test('Vaikuntha Ekadashi 2026 ≈ 20 December', () => expectNear2026('vaikuntha_ekadashi', DateTime.utc(2026, 12, 20)),
        timeout: const Timeout(Duration(minutes: 5)));
    test('Kalabhairav Jayanti 2026 ≈ 1 December', () => expectNear2026('kalabhairav_jayanti', DateTime.utc(2026, 12, 1)),
        timeout: const Timeout(Duration(minutes: 5)));
  });
}
