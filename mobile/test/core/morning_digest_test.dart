import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/morning_digest.dart';

void main() {
  setUp(() => currentLang = AppLang.en);

  test('greeting uses the name when there is one', () {
    expect(digestTitle(name: 'Satya'), 'Good morning, Satya');
    expect(digestTitle(name: ''), 'Good morning');
  });

  test('a festival on the day replaces the greeting', () {
    expect(digestTitle(name: 'Satya', festival: 'Makar Sankranti'), 'Happy Makar Sankranti');
  });

  test('body says nothing is due, or lists up to three items and the rest', () {
    expect(digestBody([]), 'Nothing is due today. Have a good day.');
    expect(digestBody(['Rent', 'EMI']), 'Due today: Rent, EMI');
    expect(digestBody(['a', 'b', 'c', 'd', 'e']), 'Due today: a, b, c · and 2 more');
  });

  test('digest text is shown in the chosen language', () {
    currentLang = AppLang.hi;
    expect(digestTitle(name: ''), 'शुभ प्रभात');
    expect(digestBody([]), 'आज कुछ देय नहीं है। शुभ दिन!');
  });
}
