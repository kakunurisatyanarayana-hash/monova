import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/i18n.dart';

const _newLangs = [
  AppLang.bn,
  AppLang.mr,
  AppLang.ta,
  AppLang.kn,
  AppLang.ml,
  AppLang.gu,
  AppLang.pa,
  AppLang.or,
  AppLang.ur,
  AppLang.as,
];

void main() {
  tearDown(() => currentLang = AppLang.en);

  test('fromCode finds every language by its code', () {
    for (final l in AppLang.values) {
      expect(AppLang.fromCode(l.code), l);
    }
  });

  test('fromCode falls back to English for unknown or missing codes', () {
    expect(AppLang.fromCode('xx'), AppLang.en);
    expect(AppLang.fromCode(null), AppLang.en);
  });

  test('every language has a non-empty native label', () {
    expect(AppLang.values.length, 13);
    for (final l in AppLang.values) {
      expect(l.label.trim(), isNotEmpty, reason: l.code);
    }
  });

  test('each new language translates sample keys, not English', () {
    const samples = ['nav_home', 'nav_settings', 'sign_in'];
    for (final lang in _newLangs) {
      currentLang = lang;
      var different = 0;
      for (final key in samples) {
        if (tr(key) != _english(key)) different++;
      }
      expect(different, samples.length, reason: '${lang.code} should translate ${samples.join(', ')}');
    }
  });

  test('English and the original languages keep their labels', () {
    currentLang = AppLang.en;
    expect(tr('nav_home'), 'Home');
    currentLang = AppLang.hi;
    expect(tr('nav_home'), 'होम');
    currentLang = AppLang.te;
    expect(tr('nav_home'), 'హోమ్');
  });

  test('an unknown key returns the key itself', () {
    currentLang = AppLang.bn;
    expect(tr('no_such_key_xyz'), 'no_such_key_xyz');
  });
}

String _english(String key) {
  const en = {'nav_home': 'Home', 'nav_settings': 'Settings', 'sign_in': 'Sign in'};
  return en[key]!;
}
