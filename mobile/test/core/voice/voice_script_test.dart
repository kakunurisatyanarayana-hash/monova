import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/voice/voice_script.dart';

void main() {
  test('detects the writing system of spoken text', () {
    expect(scriptLanguageCode('కల్పన'), 'te');
    expect(scriptLanguageCode('संदीप'), 'hi');
    expect(scriptLanguageCode('Sandeep'), isNull);
    expect(scriptLanguageCode('Ravi 500 add'), isNull);
    expect(scriptLanguageCode(''), isNull);
  });

  test('mixed speech stays with the language that is mostly used', () {
    // Telugu and English in equal amounts: no language is guessed, so nothing is switched.
    expect(scriptLanguageCode('రవి 500 add'), isNull);
    // Mostly Telugu letters: detected as Telugu.
    expect(scriptLanguageCode('కల్పన కు ఐదు వందలు add'), 'te');
    // English words with one Telugu name: mostly English, so no mismatch when the mic is English.
    expect(scriptLanguageCode('add 500 to కల్పన today please'), isNull);
  });

  test('same writing system is not a mismatch', () {
    expect(sameWriting('hi', 'mr'), isTrue);
    expect(sameWriting('as', 'bn'), isTrue);
    expect(sameWriting('te', 'en'), isFalse);
    expect(sameWriting('te', 'hi'), isFalse);
  });

  test('romanized Telugu or Hindi spoken with English selected is detected', () {
    expect(romanizedLanguageHint('kalpana ki ayidu vandalu ivvu'), 'te');
    expect(romanizedLanguageHint('ramesh ko paanch sau rupaye likho'), 'hi');
    expect(romanizedLanguageHint('Ravi 500 add'), isNull);
    expect(romanizedLanguageHint('add five hundred to Ravi'), isNull);
    expect(romanizedLanguageHint('kaadu'), isNull);
  });
}
