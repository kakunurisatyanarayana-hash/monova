import '../../core/i18n.dart';
import '../../core/panchang/elements.dart';

/// Display text for panchang data. The English names stay in the logic (they are ids); only what is shown is
/// translated. When a translation is missing the English name is shown, so nothing goes blank.
String _or(String key, String fallback) {
  final text = tr(key);
  return text == key ? fallback : text;
}

String festivalNameText(String id, String fallback) => _or('fest_name_$id', fallback);

String festivalNoteText(String id, String fallback) => _or('fest_note_$id', fallback);

String tithiText(int index, String fallback) => _or('pan_tithi_$index', fallback);

String nakshatraText(int index, String fallback) => _or('pan_nak_$index', fallback);

String yogaText(int index, String fallback) => _or('pan_yoga_$index', fallback);

String rashiText(int index, String fallback) => _or('pan_rashi_$index', fallback);

String varaText(int index, String fallback) => _or('pan_vara_$index', fallback);

String karanaText(String name, String fallback) => _or('pan_karana_${name.toLowerCase()}', fallback);

String monthText(String name, String fallback) => _or('pan_month_${name.toLowerCase()}', fallback);

String paksha(bool shukla) => shukla ? _or('pan_paksha_shukla', 'Shukla') : _or('pan_paksha_krishna', 'Krishna');

String traditionText(String tradition, String fallback) => _or('trad_$tradition', fallback);

/// Tithi name as shown on screen, for example "Shukla Dwitiya", "Purnima" or "Amavasya" (tithi 1 to 30).
String tithiPeriodText(int tithiNumber) {
  if (tithiNumber == 15) return tithiText(14, 'Purnima');
  if (tithiNumber == 30) return tithiText(15, 'Amavasya');
  final base = tithiNumber <= 15 ? tithiNumber : tithiNumber - 15;
  return trf('pscr_tithi_period', {'paksha': paksha(tithiNumber <= 15), 'tithi': tithiText(base - 1, Elements.tithiNames[base - 1])});
}

/// Weekday of the Hindu panchang, from its English name (Ravivara ...), shown in the current language.
String varaLabel(String english) {
  final i = Elements.varaNames.indexOf(english);
  return i < 0 ? english : varaText(i, english);
}

/// Lunar month shown on the day card, for example "Chaitra", "Adhika Chaitra" or "Kshaya Chaitra".
String amantaLabel(String english) {
  const adhika = 'Adhika ';
  const kshaya = 'Kshaya ';
  if (english.startsWith(adhika)) {
    return trf('pan_adhika', {'month': monthText(english.substring(adhika.length), english.substring(adhika.length))});
  }
  if (english.startsWith(kshaya)) {
    return trf('pan_kshaya', {'month': monthText(english.substring(kshaya.length), english.substring(kshaya.length))});
  }
  return monthText(english, english);
}

/// Set by the calendar's "Plain 0-9 numbers" option. When on, numbers show as 0-9 in every language; when off, in the language's own digits.
bool plainCalendarDigits = false;

/// Numbers and dates in the language's own digits, or plain 0-9 when the person chose that on the calendar.
String numberText(Object value) => plainCalendarDigits ? '$value' : localDigits('$value');
