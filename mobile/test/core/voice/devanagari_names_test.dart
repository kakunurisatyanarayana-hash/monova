import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/voice/name_sound.dart';
import 'package:monova_app/core/voice/voice_actions.dart';

void main() {
  test('a Hindi-saved name matches the same name said in English', () {
    expect(nameSoundKey('संदीप'), nameSoundKey('Sandeep'));
    expect(matchNameIndexes(['संदीप', 'Ravi'], 'Sandeep'), [0]);
    expect(matchNameIndexes(['Sandeep', 'Ravi'], 'संदीप'), [0]);
  });

  test('Telugu names still match as before', () {
    expect(nameSoundKey('కల్పన'), nameSoundKey('Kalpana'));
    expect(matchNameIndexes(['కల్పన', 'Ravi'], 'Kalpana'), [0]);
  });

  test('a Devanagari name with anusvara and a long vowel', () {
    expect(nameSoundKey('नरेंद्र'), nameSoundKey('Narendra'));
    expect(nameSoundKey('लक्ष्मी'), nameSoundKey('Lakshmi'));
  });
}
