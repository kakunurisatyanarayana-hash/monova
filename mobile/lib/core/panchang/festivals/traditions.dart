/// Festivals and public days of other traditions, and national days. These do not need the Moon or the Sun
/// except where noted, so they are computed here directly.
///
/// Gregorian dates are fixed. Christian movable feasts use the Western computus (Easter).
/// Islamic dates use the tabular (arithmetic) Hijri calendar, which can differ by a day or two from the sighted
/// moon, so they are marked approximate. Lunar festivals from other traditions (Mahavir Jayanti, Guru Nanak Jayanti,
/// Buddha Purnima) are listed in rules.dart with their tradition.
library;

/// Traditions a user can show or hide on the calendar.
const traditionOrder = ['hindu', 'civil', 'international', 'observance', 'christian', 'islamic', 'sikh', 'jain', 'buddhist', 'parsi'];

const traditionLabels = {
  'hindu': 'Hindu',
  'civil': 'National',
  'international': 'UN days',
  'observance': 'Observances',
  'christian': 'Christian',
  'islamic': 'Islamic',
  'sikh': 'Sikh',
  'jain': 'Jain',
  'buddhist': 'Buddhist',
  'parsi': 'Parsi',
};

enum FixedKind { gregorian, easter, islamic, weekdayOfMonth }

class FixedFestival {
  const FixedFestival({
    required this.id,
    required this.name,
    required this.tradition,
    required this.kind,
    this.month = 0,
    this.day = 0,
    this.easterOffset = 0,
    this.weekday = 0,
    this.approx = false,
    this.note = '',
  });

  /// For [FixedKind.weekdayOfMonth]: the weekday (DateTime.monday..sunday), with [day] as which occurrence (2 = second).
  final int weekday;

  final String id;
  final String name;
  final String tradition;
  final FixedKind kind;

  /// Gregorian month and day for [FixedKind.gregorian], or Hijri month and day for [FixedKind.islamic].
  final int month;
  final int day;

  /// Days from Easter Sunday, for [FixedKind.easter].
  final int easterOffset;

  /// True when the date is calculated by a rule that can differ from the local observance by a day or two.
  final bool approx;
  final String note;
}

const fixedFestivals = <FixedFestival>[
  // National (India)
  FixedFestival(id: 'valentines_day', name: "Valentine's Day", tradition: 'observance', kind: FixedKind.gregorian, month: 2, day: 14),
  FixedFestival(id: 'april_fools', name: "April Fools' Day", tradition: 'observance', kind: FixedKind.gregorian, month: 4, day: 1),
  FixedFestival(id: 'labour_day', name: 'Labour Day', tradition: 'observance', kind: FixedKind.gregorian, month: 5, day: 1),
  FixedFestival(id: 'halloween', name: 'Halloween', tradition: 'observance', kind: FixedKind.gregorian, month: 10, day: 31),
  FixedFestival(id: 'new_year', name: "New Year's Day", tradition: 'civil', kind: FixedKind.gregorian, month: 1, day: 1),
  FixedFestival(id: 'republic_day', name: 'Republic Day', tradition: 'civil', kind: FixedKind.gregorian, month: 1, day: 26),
  FixedFestival(id: 'ambedkar_jayanti', name: 'Ambedkar Jayanti', tradition: 'civil', kind: FixedKind.gregorian, month: 4, day: 14),
  FixedFestival(id: 'independence_day', name: 'Independence Day', tradition: 'civil', kind: FixedKind.gregorian, month: 8, day: 15),
  FixedFestival(id: 'gandhi_jayanti', name: 'Gandhi Jayanti', tradition: 'civil', kind: FixedKind.gregorian, month: 10, day: 2),

  // International observances (United Nations days and widely kept awareness days)
  FixedFestival(id: 'world_wetlands_day', name: 'World Wetlands Day', tradition: 'international', kind: FixedKind.gregorian, month: 2, day: 2),
  FixedFestival(id: 'womens_day', name: "International Women's Day", tradition: 'international', kind: FixedKind.gregorian, month: 3, day: 8),
  FixedFestival(id: 'world_water_day', name: 'World Water Day', tradition: 'international', kind: FixedKind.gregorian, month: 3, day: 22),
  FixedFestival(id: 'world_press_freedom_day', name: 'World Press Freedom Day', tradition: 'international', kind: FixedKind.gregorian, month: 5, day: 3),
  FixedFestival(id: 'world_health_day', name: 'World Health Day', tradition: 'international', kind: FixedKind.gregorian, month: 4, day: 7),
  FixedFestival(id: 'earth_day', name: 'Earth Day', tradition: 'international', kind: FixedKind.gregorian, month: 4, day: 22),
  FixedFestival(id: 'families_day', name: 'International Day of Families', tradition: 'international', kind: FixedKind.gregorian, month: 5, day: 15),
  FixedFestival(id: 'museum_day', name: 'International Museum Day', tradition: 'international', kind: FixedKind.gregorian, month: 5, day: 18),
  FixedFestival(id: 'world_environment_day', name: 'World Environment Day', tradition: 'international', kind: FixedKind.gregorian, month: 6, day: 5),
  FixedFestival(id: 'world_blood_donor_day', name: 'World Blood Donor Day', tradition: 'international', kind: FixedKind.gregorian, month: 6, day: 14),
  FixedFestival(id: 'yoga_day', name: 'International Day of Yoga', tradition: 'international', kind: FixedKind.gregorian, month: 6, day: 21),
  FixedFestival(id: 'world_population_day', name: 'World Population Day', tradition: 'international', kind: FixedKind.gregorian, month: 7, day: 11),
  FixedFestival(id: 'world_literacy_day', name: 'International Literacy Day', tradition: 'international', kind: FixedKind.gregorian, month: 9, day: 8),
  FixedFestival(id: 'peace_day', name: 'International Day of Peace', tradition: 'international', kind: FixedKind.gregorian, month: 9, day: 21),
  FixedFestival(id: 'older_persons_day', name: 'International Day of Older Persons', tradition: 'international', kind: FixedKind.gregorian, month: 10, day: 1),
  FixedFestival(id: 'teachers_day', name: "World Teachers' Day", tradition: 'international', kind: FixedKind.gregorian, month: 10, day: 5),
  FixedFestival(id: 'world_food_day', name: 'World Food Day', tradition: 'international', kind: FixedKind.gregorian, month: 10, day: 16),
  FixedFestival(id: 'un_day', name: 'United Nations Day', tradition: 'international', kind: FixedKind.gregorian, month: 10, day: 24),
  FixedFestival(id: 'mens_day', name: "International Men's Day", tradition: 'international', kind: FixedKind.gregorian, month: 11, day: 19),
  FixedFestival(id: 'childrens_day', name: "World Children's Day", tradition: 'international', kind: FixedKind.gregorian, month: 11, day: 20),
  FixedFestival(id: 'world_aids_day', name: 'World AIDS Day', tradition: 'international', kind: FixedKind.gregorian, month: 12, day: 1),
  FixedFestival(id: 'disability_day', name: 'International Day of Persons with Disabilities', tradition: 'international', kind: FixedKind.gregorian, month: 12, day: 3),
  FixedFestival(id: 'human_rights_day', name: 'Human Rights Day', tradition: 'international', kind: FixedKind.gregorian, month: 12, day: 10),
  FixedFestival(id: 'mothers_day', name: "Mother's Day", tradition: 'international', kind: FixedKind.weekdayOfMonth, month: 5, day: 2, weekday: DateTime.sunday),
  FixedFestival(id: 'fathers_day', name: "Father's Day", tradition: 'international', kind: FixedKind.weekdayOfMonth, month: 6, day: 3, weekday: DateTime.sunday),

  // Christian
  FixedFestival(id: 'epiphany', name: 'Epiphany', tradition: 'christian', kind: FixedKind.gregorian, month: 1, day: 6),
  FixedFestival(id: 'ash_wednesday', name: 'Ash Wednesday', tradition: 'christian', kind: FixedKind.easter, easterOffset: -46),
  FixedFestival(id: 'good_friday', name: 'Good Friday', tradition: 'christian', kind: FixedKind.easter, easterOffset: -2),
  FixedFestival(id: 'easter', name: 'Easter Sunday', tradition: 'christian', kind: FixedKind.easter),
  FixedFestival(id: 'ascension', name: 'Ascension Day', tradition: 'christian', kind: FixedKind.easter, easterOffset: 39),
  FixedFestival(id: 'pentecost', name: 'Pentecost', tradition: 'christian', kind: FixedKind.easter, easterOffset: 49),
  FixedFestival(id: 'christmas', name: 'Christmas Day', tradition: 'christian', kind: FixedKind.gregorian, month: 12, day: 25),
  // Hindu observance on the same date: worship of the holy basil (Tulsi). Fixed by the calendar, not by the lunar month.
  FixedFestival(id: 'tulsi_pujan_diwas', name: 'Tulsi Pujan Diwas', tradition: 'hindu', kind: FixedKind.gregorian, month: 12, day: 25),
  FixedFestival(id: 'navroz', name: 'Navroz (Parsi New Year)', tradition: 'parsi', kind: FixedKind.gregorian, month: 3, day: 21, approx: true,
      note: 'Parsi and Iranian new year, on or about 21 March. Dates are approximate; confirm with the local calendar.'),

  // Islamic (tabular Hijri, approximate by a day or two)
  FixedFestival(id: 'islamic_new_year', name: 'Islamic New Year', tradition: 'islamic', kind: FixedKind.islamic, month: 1, day: 1, approx: true),
  FixedFestival(id: 'ashura', name: 'Ashura', tradition: 'islamic', kind: FixedKind.islamic, month: 1, day: 10, approx: true),
  FixedFestival(id: 'ramadan_start', name: 'Ramadan begins', tradition: 'islamic', kind: FixedKind.islamic, month: 9, day: 1, approx: true),
  FixedFestival(id: 'laylat_al_qadr', name: 'Laylat al-Qadr', tradition: 'islamic', kind: FixedKind.islamic, month: 9, day: 27, approx: true),
  FixedFestival(id: 'eid_al_fitr', name: 'Eid al-Fitr', tradition: 'islamic', kind: FixedKind.islamic, month: 10, day: 1, approx: true),
  FixedFestival(id: 'eid_al_adha', name: 'Eid al-Adha', tradition: 'islamic', kind: FixedKind.islamic, month: 12, day: 10, approx: true),
  FixedFestival(id: 'mawlid', name: 'Milad-un-Nabi (Mawlid)', tradition: 'islamic', kind: FixedKind.islamic, month: 3, day: 12, approx: true),
];

/// Gregorian Easter Sunday (Western churches), by the anonymous Gregorian computus.
DateTime easterSunday(int year) {
  final a = year % 19;
  final b = year ~/ 100;
  final c = year % 100;
  final d = b ~/ 4;
  final e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4;
  final k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final month = (h + l - 7 * m + 114) ~/ 31;
  final day = ((h + l - 7 * m + 114) % 31) + 1;
  return DateTime.utc(year, month, day);
}

/// Julian Day Number (integer) of a Gregorian calendar date.
int jdnFromGregorian(int y, int m, int d) {
  final a = (m - 14) ~/ 12;
  return (1461 * (y + 4800 + a)) ~/ 4 + (367 * (m - 2 - 12 * a)) ~/ 12 - (3 * ((y + 4900 + a) ~/ 100)) ~/ 4 + d - 32075;
}

/// Gregorian date (UTC midnight) of a Julian Day Number.
DateTime gregorianFromJdn(int jdn) {
  final l = jdn + 68569;
  final n = (4 * l) ~/ 146097;
  final l2 = l - (146097 * n + 3) ~/ 4;
  final i = (4000 * (l2 + 1)) ~/ 1461001;
  final l3 = l2 - (1461 * i) ~/ 4 + 31;
  final j = (80 * l3) ~/ 2447;
  final d = l3 - (2447 * j) ~/ 80;
  final l4 = j ~/ 11;
  final m = j + 2 - 12 * l4;
  final y = 100 * (n - 49) + i + l4;
  return DateTime.utc(y, m, d);
}

/// Julian Day Number of a tabular Hijri date (1 Muharram 1 AH is 1948439 in this calendar).
int jdnFromHijri(int y, int m, int d) =>
    d + (29.5 * (m - 1)).ceil() + (y - 1) * 354 + (3 + 11 * y) ~/ 30 + 1948438;

/// Hijri (year, month, day) of a Julian Day Number, using the tabular calendar.
({int year, int month, int day}) hijriFromJdn(int jdn) {
  var y = ((jdn - 1948439) * 30) ~/ 10631 + 1;
  while (jdnFromHijri(y + 1, 1, 1) <= jdn) {
    y++;
  }
  while (jdnFromHijri(y, 1, 1) > jdn) {
    y--;
  }
  var m = 1;
  while (m < 12 && jdnFromHijri(y, m + 1, 1) <= jdn) {
    m++;
  }
  return (year: y, month: m, day: jdn - jdnFromHijri(y, m, 1) + 1);
}

class TraditionalDay {
  const TraditionalDay({required this.festival, required this.date});

  final FixedFestival festival;

  /// Civil date, as UTC midnight.
  final DateTime date;
}

/// Every fixed, Easter-based and Islamic festival whose date falls in the Gregorian [year].
List<TraditionalDay> traditionalDaysInYear(int year) {
  final out = <TraditionalDay>[];
  final easter = easterSunday(year);
  final firstJdn = jdnFromGregorian(year, 1, 1);
  final lastJdn = jdnFromGregorian(year, 12, 31);
  for (final f in fixedFestivals) {
    switch (f.kind) {
      case FixedKind.gregorian:
        out.add(TraditionalDay(festival: f, date: DateTime.utc(year, f.month, f.day)));
      case FixedKind.easter:
        out.add(TraditionalDay(festival: f, date: easter.add(Duration(days: f.easterOffset))));
      case FixedKind.weekdayOfMonth:
        // The first [weekday] of the month, then (day - 1) weeks later.
        final first = DateTime.utc(year, f.month, 1);
        final offset = (f.weekday - first.weekday + 7) % 7;
        out.add(TraditionalDay(festival: f, date: first.add(Duration(days: offset + 7 * (f.day - 1)))));
      case FixedKind.islamic:
        // Hijri dates recur about 11 days earlier each year, so scan the Gregorian year.
        for (var jdn = firstJdn; jdn <= lastJdn; jdn++) {
          final h = hijriFromJdn(jdn);
          if (h.month == f.month && h.day == f.day) {
            out.add(TraditionalDay(festival: f, date: gregorianFromJdn(jdn)));
          }
        }
    }
  }
  return out;
}
