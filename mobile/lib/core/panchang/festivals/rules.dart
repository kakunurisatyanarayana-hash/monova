/// Festival rules. A festival is a rule, not a date: it says which lunar month, paksha and tithi it falls on,
/// and at what part of the day the tithi must prevail. The engine finds each year's date from the astronomy.
///
/// Tithi numbers: 1–15 are Shukla (15 is Purnima), 16–30 are Krishna (30 is Amavasya).
/// Months use the Amanta system (see calendar.dart). A rule with no [month] matches every month.
///
/// Every rule starts with [verified] false. A rule becomes verified only after its dates match a printed
/// Panchangam for every test year (P9). Regional differences are noted; the regional profile (P5) selects them.
library;

enum Observance {
  /// Tithi at sunrise (udaya tithi).
  sunrise,

  /// Tithi at midday: halfway between sunrise and sunset (madhyahna).
  madhyahna,

  /// Tithi at the afternoon part of the day: three fifths of the way from sunrise to sunset (aparahna).
  aparahna,

  /// Tithi during pradosh, the evening period after sunset. Observance is taken 1 hour 12 minutes after sunset.
  pradosh,

  /// Tithi at midnight (nishita): halfway between sunset and the next sunrise.
  nishita,

  /// Tithi at moonrise.
  moonrise,
}

class FestivalRule {
  const FestivalRule({
    required this.id,
    required this.name,
    this.month,
    this.tithis = const [],
    this.solarRashi,
    this.observance = Observance.sunrise,
    this.allowAdhika = false,
    this.regions = const [],
    this.tradition = 'hindu',
    this.verified = false,
    this.note = '',
    this.relativeTo,
    this.dayOffset = 0,
    this.weekdayBefore,
    this.nakshatra,
  });

  /// For a festival on a given weekday before another festival: DateTime weekday (1 Monday to 7 Sunday).
  /// The latest such weekday strictly before the anchor is used, and [dayOffset] is ignored.
  final int? weekdayBefore;

  /// For a festival on a lunar star (nakshatra, 0 to 26) at sunrise, within the solar month of [solarRashi].
  final int? nakshatra;

  /// For a festival that is a fixed number of days from another festival: the id of that festival.
  final String? relativeTo;

  /// Days from [relativeTo]: -1 is the day before, +1 the day after.
  final int dayOffset;

  /// Who observes it: hindu, sikh, jain or buddhist. Gregorian and Islamic days are in traditions.dart.
  final String tradition;

  final String id;
  final String name;

  /// Amanta month name, or null for any month.
  final String? month;

  /// Tithi numbers 1–30 that the festival falls on. Empty for a solar festival.
  final List<int> tithis;

  /// For a solar festival: the rashi index the Sun enters (9 is Makara).
  final int? solarRashi;

  final Observance observance;

  /// Whether the festival may fall in an Adhika month. Most festivals do not.
  final bool allowAdhika;

  /// Traditions where this rule applies. Empty means the rule is generic (to be refined per region in P5).
  final List<String> regions;

  final bool verified;

  /// What is known and what still needs checking.
  final String note;
}

/// Starter catalogue of festivals named in the specification (section 3). Dates are never stored; they come from these rules.
const festivalRules = <FestivalRule>[
  FestivalRule(id: 'ugadi', name: 'Ugadi', month: 'Chaitra', tithis: [1], regions: ['telugu', 'kannada'],
      note: 'Chaitra Shukla pratipada at sunrise. Gudi Padwa (Marathi) uses the same rule.'),
  FestivalRule(id: 'gudi_padwa', name: 'Gudi Padwa', month: 'Chaitra', tithis: [1], regions: ['marathi'],
      note: 'Same rule as Ugadi.'),
  FestivalRule(id: 'ram_navami', name: 'Sri Rama Navami', month: 'Chaitra', tithis: [9], observance: Observance.madhyahna,
      note: 'Chaitra Shukla navami at midday.'),
  FestivalRule(id: 'hanuman_jayanti', name: 'Hanuman Jayanti', month: 'Chaitra', tithis: [15],
      note: 'Chaitra Purnima (North Indian). Other traditions use different dates; regional rules in P5.'),
  FestivalRule(id: 'akshaya_tritiya', name: 'Akshaya Tritiya', month: 'Vaishakha', tithis: [3],
      note: 'Vaishakha Shukla tritiya at sunrise.'),
  FestivalRule(id: 'narasimha_jayanti', name: 'Narasimha Jayanti', month: 'Vaishakha', tithis: [14], observance: Observance.pradosh,
      note: 'Approximate: Vaishakha Shukla chaturdashi during pradosh. Confirm against a reference.'),
  FestivalRule(id: 'guru_purnima', name: 'Guru Purnima', month: 'Ashadha', tithis: [15],
      note: 'Ashadha Purnima.'),
  FestivalRule(id: 'nag_panchami', name: 'Nag Panchami', month: 'Shravana', tithis: [5],
      note: 'Shravana Shukla panchami at sunrise. Some regions use Bhadrapada.'),
  FestivalRule(id: 'raksha_bandhan', name: 'Raksha Bandhan', month: 'Shravana', tithis: [15], observance: Observance.aparahna,
      note: 'Shravana Purnima in the afternoon.'),
  FestivalRule(id: 'janmashtami', name: 'Krishna Janmashtami', month: 'Shravana', tithis: [23], observance: Observance.nishita,
      note: 'Amanta Shravana Krishna ashtami at midnight. In Purnimanta naming this is Bhadrapada Krishna ashtami.'),
  FestivalRule(id: 'ganesh_chaturthi', name: 'Ganesh Chaturthi', month: 'Bhadrapada', tithis: [4], observance: Observance.madhyahna,
      note: 'Bhadrapada Shukla chaturthi at midday.'),
  FestivalRule(id: 'navaratri', name: 'Navaratri (Sharad)', month: 'Ashvina', tithis: [1],
      note: 'Ashvina Shukla pratipada at sunrise. Start day of the nine nights.'),
  FestivalRule(id: 'durga_ashtami', name: 'Durga Ashtami', month: 'Ashvina', tithis: [8],
      note: 'Ashvina Shukla ashtami at sunrise.'),
  FestivalRule(id: 'vijayadashami', name: 'Vijayadashami', month: 'Ashvina', tithis: [10], observance: Observance.aparahna,
      note: 'Ashvina Shukla dashami in the afternoon.'),
  FestivalRule(id: 'dhanteras', name: 'Dhanteras', month: 'Ashvina', tithis: [28], observance: Observance.pradosh,
      note: 'Krishna trayodashi of Kartika (purnimanta), which is Ashvina Krishna trayodashi in amanta, during pradosh.'),
  FestivalRule(id: 'deepavali', name: 'Deepavali (Lakshmi Puja)', month: 'Ashvina', tithis: [30], observance: Observance.pradosh,
      note: 'Ashvina Amavasya during pradosh. The tithi often spans two days; the tie-break rule decides (see the engine).'),
  FestivalRule(id: 'bhai_dooj', name: 'Bhai Dooj', month: 'Kartika', tithis: [2],
      note: 'Kartika Shukla dwitiya at sunrise.'),
  FestivalRule(id: 'kartika_purnima', name: 'Kartika Purnima', month: 'Kartika', tithis: [15],
      note: 'Kartika Purnima.'),
  FestivalRule(id: 'maha_shivaratri', name: 'Maha Shivaratri', month: 'Magha', tithis: [29], observance: Observance.nishita,
      note: 'Magha Krishna chaturdashi at midnight (amanta). Purnimanta naming calls this Phalguna Krishna chaturdashi.'),
  FestivalRule(id: 'holi', name: 'Holi (Dhulandi)', month: 'Phalguna', tithis: [16],
      note: 'The day after Phalguna Purnima (Holika Dahan). Phalguna Krishna pratipada at sunrise.'),
  FestivalRule(id: 'makar_sankranti', name: 'Makar Sankranti', solarRashi: 9,
      note: 'The Sun enters Makara. The day is the one whose sunrise-to-sunrise period holds the entry. The punya kaal convention varies by region; confirm.'),
  FestivalRule(id: 'bhogi', name: 'Bhogi', relativeTo: 'makar_sankranti', dayOffset: -1,
      note: 'The day before Makar Sankranti (Pausha last day). Telugu and Tamil observance; confirm the day with the local Panchangam.'),
  FestivalRule(id: 'kanuma', name: 'Kanuma (Mattu Pongal)', relativeTo: 'makar_sankranti', dayOffset: 1,
      note: 'The day after Makar Sankranti. Known as Kanuma in Andhra Pradesh and Telangana, and Mattu Pongal in Tamil Nadu; confirm the day with the local Panchangam.'),
  FestivalRule(id: 'lohri', name: 'Lohri', relativeTo: 'makar_sankranti', dayOffset: -1,
      note: 'Punjab bonfire on the night before Makar Sankranti. Dates are unverified; confirm with the local Panchangam.'),
  FestivalRule(id: 'thai_pongal', name: 'Thai Pongal', relativeTo: 'makar_sankranti', dayOffset: 0,
      note: 'Tamil harvest festival on Makar Sankranti. Dates are unverified; confirm with the local Panchangam.'),
  FestivalRule(id: 'bohag_bihu', name: 'Bohag Bihu (Rongali)', solarRashi: 1,
      note: 'Assam new year, on the day the Sun enters Mesha. Dates are unverified; confirm with the local Panchangam.'),
  FestivalRule(id: 'rath_yatra', name: 'Rath Yatra', month: 'Ashadha', tithis: [2],
      note: 'Ashadha Shukla dwitiya at sunrise, the chariot festival of Jagannath. Dates are unverified; confirm with the local Panchangam.'),
  FestivalRule(id: 'paryushan', name: 'Paryushan', month: 'Bhadrapada', tithis: [5], tradition: 'jain',
      note: 'Jain festival of forgiveness, from Bhadrapada Shukla panchami. Dates are unverified; confirm with the local Panchangam.'),
  FestivalRule(id: 'karthika_deepam', name: 'Karthika Deepam', relativeTo: 'kartika_purnima', dayOffset: 0,
      note: 'Telugu lamp festival on Kartika Purnima. Published 2026 dates differ by a day between sources (23 and 24 November); confirm with a local panchang.'),
  FestivalRule(id: 'bathukamma', name: 'Bathukamma (Engili Pula)', relativeTo: 'mahalaya_amavasya', dayOffset: 0,
      note: 'Telangana flower festival, starting on Mahalaya Amavasya. It runs nine days to Saddula Bathukamma; this entry marks the first day only. Confirm with a local panchang.'),
  FestivalRule(id: 'onam', name: 'Onam (Thiruvonam)', nakshatra: 21, solarRashi: 4,
      note: 'Thiruvonam: the Shravana star at sunrise while the Sun is in Simha (Malayalam month of Chingam). Dates are unverified; Kerala almanacs can differ by a day.'),
  FestivalRule(id: 'varalakshmi_vratam', name: 'Varalakshmi Vratam', relativeTo: 'raksha_bandhan', weekdayBefore: 5,
      note: 'The Friday before Shravana Purnima. Telugu calendars give 21 August 2026; some other panchangs give 28 August. Confirm locally.'),
  FestivalRule(id: 'ratha_saptami', name: 'Ratha Saptami', month: 'Magha', tithis: [7],
      note: 'Magha Shukla saptami at sunrise.'),
  FestivalRule(id: 'ekadashi', name: 'Ekadashi', tithis: [11, 26],
      note: 'Every month, Shukla and Krishna, at sunrise. Smarta and Vaishnava observance differ; the regional profile decides.'),
  FestivalRule(id: 'purnima', name: 'Purnima', tithis: [15], note: 'Full moon day, at sunrise.'),
  FestivalRule(id: 'amavasya', name: 'Amavasya', tithis: [30], note: 'New moon day, at sunrise.'),
  FestivalRule(id: 'pradosham', name: 'Pradosham', tithis: [13, 28], observance: Observance.pradosh,
      note: 'Trayodashi during pradosh. Both paksha.'),
  FestivalRule(id: 'sankashti_chaturthi', name: 'Sankashti Chaturthi', tithis: [19], observance: Observance.moonrise,
      note: 'Krishna chaturthi, observed at moonrise.'),
  FestivalRule(id: 'masik_shivaratri', name: 'Monthly Shivaratri', tithis: [29], observance: Observance.nishita,
      note: 'Krishna chaturdashi at midnight, every month.'),
  FestivalRule(id: 'vaikuntha_ekadashi', name: 'Vaikuntha Ekadashi', month: 'Margashirsha', tithis: [11],
      note: 'Margashirsha Shukla ekadashi at sunrise (Mokshada). Gita Jayanti falls on the same day in many traditions. Published date for Hyderabad 2026: 20 December.'),
  FestivalRule(id: 'dattatreya_jayanti', name: 'Dattatreya Jayanti', month: 'Margashirsha', tithis: [15],
      note: 'Margashirsha Purnima. Published date for 2026: 23 December. The sunrise rule gives 24 December, because Purnima is at sunrise only briefly that day. The observance convention is unresolved.'),
  FestivalRule(id: 'kalabhairav_jayanti', name: 'Kalabhairav Jayanti', month: 'Kartika', tithis: [23],
      note: 'Kartika Krishna ashtami (amanta), which is Margashirsha Krishna ashtami in purnimanta. Published date for 2026: 1 December. Observance time varies by source; sunrise is a placeholder.'),
  FestivalRule(id: 'vasant_panchami', name: 'Vasant Panchami', month: 'Magha', tithis: [5],
      note: 'Magha Shukla panchami at sunrise.'),
  FestivalRule(id: 'govardhan_puja', name: 'Govardhan Puja', month: 'Kartika', tithis: [1],
      note: 'Kartika Shukla pratipada at sunrise (North Indian). Day after Diwali.'),
  FestivalRule(id: 'chhath', name: 'Chhath Puja', month: 'Kartika', tithis: [6],
      note: 'Kartika Shukla shashthi at sunrise. The festival runs over four days; this marks the main day only.'),
  FestivalRule(id: 'karva_chauth', name: 'Karva Chauth', month: 'Kartika', tithis: [19], observance: Observance.moonrise,
      note: 'Kartika Krishna chaturthi, observed at moonrise.'),
  FestivalRule(id: 'buddha_purnima', name: 'Buddha Purnima (Vesak)', month: 'Vaishakha', tithis: [15], tradition: 'buddhist',
      note: 'Vaishakha Purnima. Some Buddhist traditions use a different lunar reckoning; check locally.'),
  FestivalRule(id: 'mahavir_jayanti', name: 'Mahavir Jayanti', month: 'Chaitra', tithis: [13], tradition: 'jain',
      note: 'Chaitra Shukla trayodashi at sunrise (Jain Shvetambar and Digambar both observe it on this tithi).'),
  FestivalRule(id: 'guru_nanak_jayanti', name: 'Guru Nanak Jayanti', month: 'Kartika', tithis: [15], tradition: 'sikh',
      note: 'Kartika Purnima, the Bikrami reckoning. The Nanakshahi calendar fixes 5 November instead; check which the gurdwara uses.'),
  FestivalRule(id: 'vaisakhi', name: 'Vaisakhi', solarRashi: 0, tradition: 'sikh',
      note: 'The Sun enters Mesha (about 13 or 14 April). Traditionally observed on that day.'),
  FestivalRule(id: 'mahalaya_amavasya', name: 'Mahalaya Amavasya', month: 'Bhadrapada', tithis: [30],
      note: 'Bhadrapada Krishna amavasya (Pitru Paksha ends). Dates vary with the amanta and purnimanta naming.'),
];
