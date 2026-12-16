// Matching spoken names to saved names across scripts, with no network and no dictionary.
// A name is written in Latin letters first, then both sides are reduced to their consonant sounds, so
// "కల్పన", "कल्पना", "கல்பனா", "Kalpana" and "Kalpna" give the same key.

const _teluguConsonants = {
  'క': 'k', 'ఖ': 'kh', 'గ': 'g', 'ఘ': 'gh', 'ఙ': 'ng', 'చ': 'ch', 'ఛ': 'chh', 'జ': 'j', 'ఝ': 'jh', 'ఞ': 'ny',
  'ట': 't', 'ఠ': 'th', 'డ': 'd', 'ఢ': 'dh', 'ణ': 'n', 'త': 't', 'థ': 'th', 'ద': 'd', 'ధ': 'dh', 'న': 'n',
  'ప': 'p', 'ఫ': 'ph', 'బ': 'b', 'భ': 'bh', 'మ': 'm', 'య': 'y', 'ర': 'r', 'ల': 'l', 'వ': 'v', 'శ': 'sh',
  'ష': 'sh', 'స': 's', 'హ': 'h', 'ళ': 'l', 'ఱ': 'r',
};

const _teluguIndependentVowels = {
  'అ': 'a', 'ఆ': 'aa', 'ఇ': 'i', 'ఈ': 'ee', 'ఉ': 'u', 'ఊ': 'oo', 'ఋ': 'ri', 'ఎ': 'e', 'ఏ': 'ee', 'ఐ': 'ai',
  'ఒ': 'o', 'ఓ': 'oo', 'ఔ': 'au',
};

/// Vowel signs written after a consonant. They replace the consonant's inherent "a".
const _teluguVowelSigns = {
  'ా': 'aa', 'ి': 'i', 'ీ': 'ee', 'ు': 'u', 'ూ': 'oo', 'ృ': 'ri', 'ె': 'e', 'ే': 'ee', 'ై': 'ai', 'ొ': 'o',
  'ో': 'oo', 'ౌ': 'au',
};

const _teluguMarks = {'ం': 'm', 'ః': 'h'};

/// Render romanized -aiah/-ayya endings for Telugu speech only.
/// Leave unknown spellings to the engine and never rewrite account data.
String teluguSpeechText(String text) {
  // Prefer the first spelling for shared sounds such as ల and ళ.
  final letters = <String, String>{};
  for (final e in _teluguConsonants.entries) {
    letters.putIfAbsent(e.value, () => e.key);
  }
  final vowels = {for (final e in _teluguVowelSigns.entries) e.value: e.key};
  return text.replaceAllMapped(
    RegExp(r'\b([a-z]{2,})(?:aiah|ayya)\b', caseSensitive: false),
    (match) {
      final stem = match[1]!.toLowerCase();
      final result = StringBuffer();
      var consonant = false;
      for (var i = 0; i < stem.length; i++) {
        final pair = i + 1 < stem.length ? stem.substring(i, i + 2) : '';
        if (pair == 'ng' && i > 0) {
          result.write('ం');
          consonant = false;
          continue;
        }
        final token = letters.containsKey(pair) || vowels.containsKey(pair)
            ? pair
            : stem[i];
        if (token.length == 2) i++;
        if (letters.containsKey(token)) {
          if (consonant) result.write('్');
          result.write(letters[token]);
          consonant = true;
        } else if (consonant && (token == 'a' || vowels.containsKey(token))) {
          if (token != 'a') result.write(vowels[token]);
          consonant = false;
        } else {
          return match[0]!;
        }
      }
      return consonant ? '${result}య్య' : match[0]!;
    },
  );
}

/// Telugu script written in Latin letters, roughly. Other text is returned unchanged.
String romanizeTelugu(String text) {
  final out = StringBuffer();
  // True when the last consonant still has its inherent "a" (no vowel sign and no virama after it).
  var inherent = false;
  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    if (_teluguConsonants.containsKey(ch)) {
      if (inherent) out.write('a');
      out.write(_teluguConsonants[ch]);
      inherent = true;
    } else if (_teluguVowelSigns.containsKey(ch)) {
      inherent = false;
      out.write(_teluguVowelSigns[ch]);
    } else if (ch == '్') {
      // Virama: the consonant before it loses its "a", as in the middle of "కల్పన".
      inherent = false;
    } else {
      if (inherent) out.write('a');
      inherent = false;
      out.write(_teluguIndependentVowels[ch] ?? _teluguMarks[ch] ?? ch);
    }
  }
  if (inherent) out.write('a');
  return out.toString();
}

/// Whether [text] has any Telugu script.
bool hasTelugu(String text) => RegExp(r'[ఀ-౿]').hasMatch(text);

/// Whether [text] has any Devanagari script (Hindi, Marathi and others).
bool hasDevanagari(String text) => RegExp(r'[ऀ-ॿ]').hasMatch(text);

/// Whether [text] has any Indic script other than Telugu: Devanagari, Bengali, Gurmukhi, Gujarati, Odia, Tamil,
/// Kannada or Malayalam. They share one block of Unicode code points, and each script's letters are distinct.
bool hasIndic(String text) => RegExp(r'[ऀ-ൿ]').hasMatch(text);

/// Whether [text] has Arabic-script letters (Urdu).
bool hasUrdu(String text) => RegExp(r'[؀-ۿ]').hasMatch(text);

/// Consonants of the Indic scripts. Each maps to a rough Latin sound; the vowel after it is "a" unless a sign follows.
const _indicConsonants = {
  // Devanagari
  'क': 'k', 'ख': 'kh', 'ग': 'g', 'घ': 'gh', 'ङ': 'n', 'च': 'ch', 'छ': 'chh', 'ज': 'j', 'झ': 'jh', 'ञ': 'n',
  'ट': 't', 'ठ': 'th', 'ड': 'd', 'ढ': 'dh', 'ण': 'n', 'त': 't', 'थ': 'th', 'द': 'd', 'ध': 'dh', 'न': 'n',
  'प': 'p', 'फ': 'ph', 'ब': 'b', 'भ': 'bh', 'म': 'm', 'य': 'y', 'र': 'r', 'ल': 'l', 'व': 'v', 'श': 'sh',
  'ष': 'sh', 'स': 's', 'ह': 'h', 'क़': 'k', 'ख़': 'kh', 'ग़': 'g', 'ज़': 'z', 'फ़': 'f', 'ड़': 'r', 'ढ़': 'rh',
  // Tamil (no aspirates: one letter covers k/g, t/d, p/b)
  'க': 'k', 'ங': 'n', 'ச': 's', 'ஜ': 'j', 'ஞ': 'n', 'ட': 't', 'ண': 'n', 'த': 't', 'ந': 'n', 'ப': 'p',
  'ம': 'm', 'ய': 'y', 'ர': 'r', 'ல': 'l', 'வ': 'v', 'ழ': 'zh', 'ள': 'l', 'ற': 'r', 'ன': 'n', 'ஷ': 'sh',
  'ஸ': 's', 'ஹ': 'h',
  // Kannada
  'ಕ': 'k', 'ಖ': 'kh', 'ಗ': 'g', 'ಘ': 'gh', 'ಙ': 'n', 'ಚ': 'ch', 'ಛ': 'chh', 'ಜ': 'j', 'ಝ': 'jh', 'ಞ': 'n',
  'ಟ': 't', 'ಠ': 'th', 'ಡ': 'd', 'ಢ': 'dh', 'ಣ': 'n', 'ತ': 't', 'ಥ': 'th', 'ದ': 'd', 'ಧ': 'dh', 'ನ': 'n',
  'ಪ': 'p', 'ಫ': 'ph', 'ಬ': 'b', 'ಭ': 'bh', 'ಮ': 'm', 'ಯ': 'y', 'ರ': 'r', 'ಲ': 'l', 'ವ': 'v', 'ಶ': 'sh',
  'ಷ': 'sh', 'ಸ': 's', 'ಹ': 'h', 'ಳ': 'l',
  // Malayalam
  'ക': 'k', 'ഖ': 'kh', 'ഗ': 'g', 'ഘ': 'gh', 'ങ': 'n', 'ച': 'ch', 'ഛ': 'chh', 'ജ': 'j', 'ഝ': 'jh', 'ഞ': 'n',
  'ട': 't', 'ഠ': 'th', 'ഡ': 'd', 'ഢ': 'dh', 'ണ': 'n', 'ത': 't', 'ഥ': 'th', 'ദ': 'd', 'ധ': 'dh', 'ന': 'n',
  'പ': 'p', 'ഫ': 'ph', 'ബ': 'b', 'ഭ': 'bh', 'മ': 'm', 'യ': 'y', 'ര': 'r', 'ല': 'l', 'വ': 'v', 'ശ': 'sh',
  'ഷ': 'sh', 'സ': 's', 'ഹ': 'h', 'ള': 'l', 'ഴ': 'zh', 'റ': 'r', 'ഩ': 'n',
  // Gujarati
  'ક': 'k', 'ખ': 'kh', 'ગ': 'g', 'ઘ': 'gh', 'ઙ': 'n', 'ચ': 'ch', 'છ': 'chh', 'જ': 'j', 'ઝ': 'jh', 'ઞ': 'n',
  'ટ': 't', 'ઠ': 'th', 'ડ': 'd', 'ઢ': 'dh', 'ણ': 'n', 'ત': 't', 'થ': 'th', 'દ': 'd', 'ધ': 'dh', 'ન': 'n',
  'પ': 'p', 'ફ': 'ph', 'બ': 'b', 'ભ': 'bh', 'મ': 'm', 'ય': 'y', 'ર': 'r', 'લ': 'l', 'વ': 'v', 'શ': 'sh',
  'ષ': 'sh', 'સ': 's', 'હ': 'h', 'ળ': 'l',
  // Gurmukhi (Punjabi)
  'ਕ': 'k', 'ਖ': 'kh', 'ਗ': 'g', 'ਘ': 'gh', 'ਙ': 'n', 'ਚ': 'ch', 'ਛ': 'chh', 'ਜ': 'j', 'ਝ': 'jh', 'ਞ': 'n',
  'ਟ': 't', 'ਠ': 'th', 'ਡ': 'd', 'ਢ': 'dh', 'ਣ': 'n', 'ਤ': 't', 'ਥ': 'th', 'ਦ': 'd', 'ਧ': 'dh', 'ਨ': 'n',
  'ਪ': 'p', 'ਫ': 'ph', 'ਬ': 'b', 'ਭ': 'bh', 'ਮ': 'm', 'ਯ': 'y', 'ਰ': 'r', 'ਲ': 'l', 'ਵ': 'v', 'ੜ': 'r',
  'ਸ': 's', 'ਹ': 'h', 'ਲ਼': 'l', 'ਖ਼': 'kh', 'ਗ਼': 'g', 'ਜ਼': 'z', 'ਫ਼': 'f',
  // Bengali (Assamese shares the script)
  'ক': 'k', 'খ': 'kh', 'গ': 'g', 'ঘ': 'gh', 'ঙ': 'n', 'চ': 'ch', 'ছ': 'chh', 'জ': 'j', 'ঝ': 'jh', 'ঞ': 'n',
  'ট': 't', 'ঠ': 'th', 'ড': 'd', 'ঢ': 'dh', 'ণ': 'n', 'ত': 't', 'থ': 'th', 'দ': 'd', 'ধ': 'dh', 'ন': 'n',
  'প': 'p', 'ফ': 'ph', 'ব': 'b', 'ভ': 'bh', 'ম': 'm', 'য': 'y', 'র': 'r', 'ল': 'l', 'শ': 'sh', 'ষ': 'sh',
  'স': 's', 'হ': 'h', 'ড়': 'r', 'ঢ়': 'rh', 'য়': 'y', 'ৎ': 't',
  // Odia
  'କ': 'k', 'ଖ': 'kh', 'ଗ': 'g', 'ଘ': 'gh', 'ଙ': 'n', 'ଚ': 'ch', 'ଛ': 'chh', 'ଜ': 'j', 'ଝ': 'jh', 'ଞ': 'n',
  'ଟ': 't', 'ଠ': 'th', 'ଡ': 'd', 'ଢ': 'dh', 'ଣ': 'n', 'ତ': 't', 'ଥ': 'th', 'ଦ': 'd', 'ଧ': 'dh', 'ନ': 'n',
  'ପ': 'p', 'ଫ': 'ph', 'ବ': 'b', 'ଭ': 'bh', 'ମ': 'm', 'ଯ': 'y', 'ର': 'r', 'ଲ': 'l', 'ଳ': 'l', 'ଵ': 'v',
  'ଶ': 'sh', 'ଷ': 'sh', 'ସ': 's', 'ହ': 'h', 'ଡ଼': 'r', 'ଢ଼': 'rh', 'ୟ': 'y',
};

/// Independent vowels of the Indic scripts.
const _indicVowels = {
  // Devanagari
  'अ': 'a', 'आ': 'aa', 'इ': 'i', 'ई': 'ee', 'उ': 'u', 'ऊ': 'oo', 'ए': 'e', 'ऐ': 'ai', 'ओ': 'o', 'औ': 'au',
  // Tamil
  'அ': 'a', 'ஆ': 'aa', 'இ': 'i', 'ஈ': 'ee', 'உ': 'u', 'ஊ': 'oo', 'எ': 'e', 'ஏ': 'ee', 'ஐ': 'ai', 'ஒ': 'o',
  'ஓ': 'oo', 'ஔ': 'au',
  // Kannada
  'ಅ': 'a', 'ಆ': 'aa', 'ಇ': 'i', 'ಈ': 'ee', 'ಉ': 'u', 'ಊ': 'oo', 'ಋ': 'ri', 'ಎ': 'e', 'ಏ': 'ee', 'ಐ': 'ai',
  'ಒ': 'o', 'ಓ': 'oo', 'ಔ': 'au',
  // Malayalam
  'അ': 'a', 'ആ': 'aa', 'ഇ': 'i', 'ഈ': 'ee', 'ഉ': 'u', 'ഊ': 'oo', 'ഋ': 'ri', 'എ': 'e', 'ഏ': 'ee', 'ഐ': 'ai',
  'ഒ': 'o', 'ഓ': 'oo', 'ഔ': 'au',
  // Gujarati
  'અ': 'a', 'આ': 'aa', 'ઇ': 'i', 'ઈ': 'ee', 'ઉ': 'u', 'ઊ': 'oo', 'ઋ': 'ri', 'ઍ': 'e', 'એ': 'e', 'ઐ': 'ai',
  'ઑ': 'o', 'ઓ': 'o', 'ઔ': 'au',
  // Gurmukhi
  'ਅ': 'a', 'ਆ': 'aa', 'ਇ': 'i', 'ਈ': 'ee', 'ਉ': 'u', 'ਊ': 'oo', 'ਏ': 'ay', 'ਐ': 'ai', 'ਓ': 'o', 'ਔ': 'au',
  // Bengali
  'অ': 'a', 'আ': 'aa', 'ই': 'i', 'ঈ': 'ee', 'উ': 'u', 'ঊ': 'oo', 'ঋ': 'ri', 'এ': 'e', 'ঐ': 'oi', 'ও': 'o',
  'ঔ': 'ou',
  // Odia
  'ଅ': 'a', 'ଆ': 'aa', 'ଇ': 'i', 'ଈ': 'ee', 'ଉ': 'u', 'ଊ': 'oo', 'ଋ': 'ri', 'ଏ': 'e', 'ଐ': 'ai', 'ଓ': 'o',
  'ଔ': 'au',
};

/// Vowel signs written after a consonant. They replace the consonant's inherent "a".
const _indicVowelSigns = {
  // Devanagari
  'ा': 'aa', 'ि': 'i', 'ी': 'ee', 'ु': 'u', 'ू': 'oo', 'ृ': 'ri', 'े': 'e', 'ै': 'ai', 'ो': 'o', 'ौ': 'au',
  // Tamil
  'ா': 'aa', 'ி': 'i', 'ீ': 'ee', 'ு': 'u', 'ூ': 'oo', 'ெ': 'e', 'ே': 'ee', 'ை': 'ai', 'ொ': 'o', 'ோ': 'oo',
  'ௌ': 'au',
  // Kannada
  'ಾ': 'aa', 'ಿ': 'i', 'ೀ': 'ee', 'ು': 'u', 'ೂ': 'oo', 'ೃ': 'ri', 'ೆ': 'e', 'ೇ': 'ee', 'ೈ': 'ai', 'ೊ': 'o',
  'ೋ': 'oo', 'ೌ': 'au',
  // Malayalam
  'ാ': 'aa', 'ി': 'i', 'ീ': 'ee', 'ു': 'u', 'ൂ': 'oo', 'ൃ': 'ri', 'െ': 'e', 'േ': 'ee', 'ൈ': 'ai', 'ൊ': 'o',
  'ോ': 'oo', 'ൗ': 'au',
  // Gujarati
  'ા': 'aa', 'િ': 'i', 'ી': 'ee', 'ુ': 'u', 'ૂ': 'oo', 'ૃ': 'ri', 'ે': 'e', 'ૅ': 'e', 'ૈ': 'ai', 'ો': 'o',
  'ૉ': 'o', 'ૌ': 'au',
  // Gurmukhi
  'ਾ': 'aa', 'ਿ': 'i', 'ੀ': 'ee', 'ੁ': 'u', 'ੂ': 'oo', 'ੇ': 'ay', 'ੈ': 'ai', 'ੋ': 'o', 'ੌ': 'au',
  // Bengali
  'া': 'aa', 'ি': 'i', 'ী': 'ee', 'ু': 'u', 'ূ': 'oo', 'ৃ': 'ri', 'ে': 'e', 'ৈ': 'oi', 'ো': 'o', 'ৌ': 'ou',
  // Odia
  'ା': 'aa', 'ି': 'i', 'ୀ': 'ee', 'ୁ': 'u', 'ୂ': 'oo', 'ୃ': 'ri', 'େ': 'e', 'ୈ': 'ai', 'ୋ': 'o', 'ୌ': 'au',
};

/// Signs that cancel the inherent "a" without a sound (virama, also called halant).
const _indicViramas = {'्', '்', '್', '്', '્', '੍', '্', '୍'};

/// Anusvara, visarga and nasal marks, with the sound they add.
const _indicMarks = {
  'ं': 'n', 'ँ': 'n', 'ः': 'h',
  'ஂ': 'n',
  'ಂ': 'n', 'ಃ': 'h',
  'ം': 'n', 'ഃ': 'h',
  'ં': 'n',
  'ਂ': 'n', 'ੰ': 'n',
  'ং': 'n', 'ঃ': 'h', 'ঁ': 'n',
  'ଂ': 'n', 'ଃ': 'h',
};

/// Nukta and similar signs that change a letter's sound but are dropped for matching.
const _indicIgnored = {'़', '਼', '়', '଼'};

/// Rough Latin spelling of the Indic scripts (Devanagari, Tamil, Kannada, Malayalam, Gujarati, Gurmukhi, Bengali,
/// Odia). Like [romanizeTelugu], vowels do not need to be exact: [nameSoundKey] drops them.
String romanizeIndic(String text) {
  final out = StringBuffer();
  // True when the last consonant still has its inherent "a" (no vowel sign and no virama after it).
  var inherent = false;
  for (final ch in text.split('')) {
    if (_indicIgnored.contains(ch)) {
      continue;
    } else if (_indicConsonants.containsKey(ch)) {
      if (inherent) out.write('a');
      out.write(_indicConsonants[ch]);
      inherent = true;
    } else if (_indicVowelSigns.containsKey(ch)) {
      inherent = false;
      out.write(_indicVowelSigns[ch]);
    } else if (_indicViramas.contains(ch)) {
      inherent = false;
    } else if (_indicMarks.containsKey(ch)) {
      if (inherent) out.write('a');
      inherent = false;
      out.write(_indicMarks[ch]);
    } else {
      if (inherent) out.write('a');
      inherent = false;
      out.write(_indicVowels[ch] ?? ch);
    }
  }
  if (inherent) out.write('a');
  return out.toString();
}

/// Devanagari is the most common Indic script in the app; kept for existing callers.
String romanizeDevanagari(String text) => romanizeIndic(text);

/// Urdu (Arabic script) written in Latin letters, consonants only. Vowel letters are dropped
/// because [nameSoundKey] drops vowels anyway.
String romanizeUrdu(String text) {
  const letters = {
    'ب': 'b', 'پ': 'p', 'ت': 't', 'ٹ': 't', 'ث': 's', 'ج': 'j', 'چ': 'ch', 'ح': 'h', 'خ': 'kh', 'د': 'd',
    'ڈ': 'd', 'ذ': 'z', 'ر': 'r', 'ڑ': 'r', 'ز': 'z', 'ژ': 'zh', 'س': 's', 'ش': 'sh', 'ص': 's', 'ض': 'z',
    'ط': 't', 'ظ': 'z', 'غ': 'gh', 'ف': 'f', 'ق': 'q', 'ک': 'k', 'ك': 'k', 'گ': 'g', 'ل': 'l', 'م': 'm',
    'ن': 'n', 'ں': 'n', 'و': 'v', 'ؤ': 'v', 'ہ': 'h', 'ه': 'h', 'ھ': 'h', 'ۃ': 'h', 'ی': 'y', 'ي': 'y',
    'ے': 'e', 'ۓ': 'e', 'ا': 'a', 'آ': 'aa',
  };
  final out = StringBuffer();
  for (final ch in text.split('')) {
    // Keep anything that is not Urdu (Latin letters in a mixed name) as it is.
    out.write(letters[ch] ?? (RegExp(r'[؀-ۿ]').hasMatch(ch) ? '' : ch));
  }
  return out.toString();
}

/// The consonant sounds of a name, in Latin letters. Spelling variants (ph/f, c/k, w/v, sh/s, ch/s) and vowels are
/// ignored. Empty when the name has no letters.
String nameSoundKey(String name) {
  // Before a velar consonant, anusvara sounds like the n in "sing".
  var s = hasTelugu(name)
      ? romanizeTelugu(name.replaceAll(RegExp('ం(?=[కఖగఘ])'), 'న్'))
      : hasIndic(name)
      ? romanizeIndic(name)
      : hasUrdu(name)
      ? romanizeUrdu(name)
      : name;
  s = s.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  s = s
      .replaceAll('ch', 's')
      .replaceAll('sh', 's')
      .replaceAll('ph', 'f')
      .replaceAll('ck', 'k')
      .replaceAll('x', 'ks')
      .replaceAll('c', 'k')
      .replaceAll('q', 'k')
      .replaceAll('w', 'v')
      .replaceAll('z', 's');
  s = s.replaceAll(RegExp(r'[aeiouyh]'), '');
  // Collapse doubled consonants: "Kallu" and "Kalu" give the same key.
  return s.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
}
