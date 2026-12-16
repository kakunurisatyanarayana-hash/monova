import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/voice/name_sound.dart';

void main() {
  group('names saved in each script match the same name spoken in Latin letters', () {
    final cases = {
      'Tamil': ['கல்பனா', 'Kalpana'],
      'Tamil name Ramesh': ['ரமேஷ்', 'Ramesh'],
      'Kannada': ['ರಮೇಶ್', 'Ramesh'],
      'Malayalam': ['രമേശ്', 'Ramesh'],
      'Gujarati': ['રમેશ', 'Ramesh'],
      'Gurmukhi (Punjabi)': ['ਰਮੇਸ਼', 'Ramesh'],
      'Bengali': ['রমেশ', 'Ramesh'],
      'Odia': ['ରମେଶ', 'Ramesh'],
      'Devanagari': ['सलमान', 'Salman'],
      'Urdu': ['سلمان', 'Salman'],
    };
    cases.forEach((script, pair) {
      test(script, () {
        expect(nameSoundKey(pair[0]), nameSoundKey(pair[1]));
        expect(nameSoundKey(pair[0]), isNotEmpty);
      });
    });
  });

  test('different names in other scripts still differ', () {
    expect(nameSoundKey('ரவி'), isNot(nameSoundKey('Kalpana')));
    expect(nameSoundKey('ಕಲ್ಪನಾ'), isNot(nameSoundKey('Ravi')));
    expect(nameSoundKey('سلمان'), isNot(nameSoundKey('Ravi')));
  });

  test('a mixed Urdu and Latin name keeps its Latin letters', () {
    expect(nameSoundKey('سلمان Ravi'), nameSoundKey('Salman Ravi'));
  });

  test('Indic and Urdu detection', () {
    expect(hasIndic('கல்பனா'), isTrue);
    expect(hasIndic('Kalpana'), isFalse);
    expect(hasUrdu('سلمان'), isTrue);
    expect(hasUrdu('Salman'), isFalse);
  });
}
