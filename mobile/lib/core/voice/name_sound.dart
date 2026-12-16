// Matching spoken names to saved names across scripts, with no network and no dictionary.
// A Telugu name is written in Latin letters first, then both sides are reduced to their consonant sounds, so
// "కల్పన", "Kalpana" and "Kalpna" give the same key.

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

/// The consonant sounds of a name, in Latin letters. Spelling variants (ph/f, c/k, w/v, sh/s, ch/s) and vowels are
/// ignored. Empty when the name has no letters.
String nameSoundKey(String name) {
  // Before a velar consonant, anusvara sounds like the n in "sing".
  var s = hasTelugu(name)
      ? romanizeTelugu(name.replaceAll(RegExp('ం(?=[కఖగఘ])'), 'న్'))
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
