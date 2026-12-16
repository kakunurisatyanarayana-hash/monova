import '../i18n.dart';

/// The app language whose writing system the spoken text mostly uses, when that is not Latin script.
/// Null when the text is Latin letters (English) or has no letters.
String? scriptLanguageCode(String text) {
  const ranges = <String, String>{
    'te': r'[ఀ-౿]',
    'hi': r'[ऀ-ॿ]',
    'bn': r'[ঀ-৿]',
    'ta': r'[஀-௿]',
    'kn': r'[ಀ-೿]',
    'ml': r'[ഀ-ൿ]',
    'gu': r'[઀-૿]',
    'pa': r'[਀-੿]',
    'or': r'[଀-୿]',
    'ur': r'[؀-ۿ]',
  };
  final latin = RegExp('[A-Za-z]').allMatches(text).length;
  String? best;
  var bestCount = 0;
  for (final e in ranges.entries) {
    final count = RegExp(e.value).allMatches(text).length;
    if (count > bestCount) {
      best = e.key;
      bestCount = count;
    }
  }
  // Mixed speech such as "Ravi 500 add" in Telugu is fine; only text mostly in another script counts.
  if (best == null || bestCount <= latin) return null;
  return best;
}

/// Devanagari covers Hindi and Marathi; Bengali script covers Assamese. Same writing means no mismatch.
String _writingFamily(String code) => switch (code) {
  'hi' || 'mr' => 'deva',
  'as' => 'bn',
  _ => code,
};

/// Whether two app languages are written with the same script.
bool sameWriting(String a, String b) => _writingFamily(a) == _writingFamily(b);

/// Shown when the microphone is set to one language but the speech is in another script.
String wrongLanguageNotice({required String heardLabel, required String micLabel, required AppLang lang}) => switch (lang) {
  AppLang.te => '$heardLabel లో విన్నాను, కానీ మైక్ $micLabel కి సెట్ చేయబడింది. $heardLabel కి మార్చి మళ్లీ చెప్పండి.',
  AppLang.hi => 'मैंने $heardLabel सुना, लेकिन माइक $micLabel पर है। $heardLabel चुनकर फिर से बोलें।',
  _ => 'I heard $heardLabel, but the microphone is set to $micLabel. Switch to $heardLabel and say it again.',
};

/// The button that switches the microphone to the heard language.
String wrongLanguageSwitchLabel({required String heardLabel, required AppLang lang}) => switch (lang) {
  AppLang.te => '$heardLabel కి మార్చి మాట్లాడండి',
  AppLang.hi => '$heardLabel चुनकर बोलें',
  _ => 'Switch to $heardLabel and speak',
};

/// Words that are almost only used in romanized (Latin-letter) Telugu or Hindi speech. Shared or English-like
/// words ("ki", "ko", "do", "par") are left out on purpose.
const _romanizedMarkers = <String, Set<String>>{
  'te': {
    'cheyyi', 'cheyandi', 'cheyali', 'ivvu', 'ivvandi', 'ichanu', 'ichindi', 'ichhi', 'pettu', 'pettandi', 'kaadu',
    'ledu', 'undi', 'avunu', 'vandalu', 'rupayalu', 'ku', 'tesuko', 'ela', 'ekkada', 'enni', 'ayindi', 'ippudu',
    'kavali', 'cheppu', 'chepandi',
  },
  'hi': {
    'kaun', 'hai', 'hain', 'mein', 'rupaye', 'rupay', 'nahi', 'haan', 'jodo', 'likho', 'kitna', 'kitne', 'hua',
    'karo', 'aur', 'wala', 'diya', 'dena', 'chahiye', 'aaj', 'bhai',
  },
};

/// The app language whose romanized words the spoken text uses, when it clearly is not English.
/// Needs at least two different marker words, and more than the other language. Null otherwise.
String? romanizedLanguageHint(String text) {
  final words = RegExp(r"[a-z]+")
      .allMatches(text.toLowerCase())
      .map((m) => m[0]!)
      .toSet();
  String? best;
  var bestCount = 0;
  var secondCount = 0;
  for (final e in _romanizedMarkers.entries) {
    final count = words.where(e.value.contains).length;
    if (count > bestCount) {
      secondCount = bestCount;
      best = e.key;
      bestCount = count;
    } else if (count > secondCount) {
      secondCount = count;
    }
  }
  if (best == null || bestCount < 2 || bestCount <= secondCount) return null;
  return best;
}
