import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/voice/voice_speak.dart';

void main() {
  test('every app language maps to its own -IN text-to-speech locale', () {
    const expected = {
      AppLang.en: 'en-IN',
      AppLang.hi: 'hi-IN',
      AppLang.te: 'te-IN',
      AppLang.bn: 'bn-IN',
      AppLang.mr: 'mr-IN',
      AppLang.ta: 'ta-IN',
      AppLang.kn: 'kn-IN',
      AppLang.ml: 'ml-IN',
      AppLang.gu: 'gu-IN',
      AppLang.pa: 'pa-IN',
      AppLang.or: 'or-IN',
      AppLang.ur: 'ur-IN',
      AppLang.as: 'as-IN',
    };
    expect(expected.length, 13);
    expect(AppLang.values.length, 13);
    for (final lang in AppLang.values) {
      expect(ttsLocaleFor(lang), expected[lang], reason: lang.name);
    }
  });

  test('a locale the device has is used as it is', () {
    expect(ttsLanguageToUse('te-IN', deviceHasVoice: true), 'te-IN');
    expect(ttsLanguageToUse('as-IN', deviceHasVoice: true), 'as-IN');
  });

  test('a locale the device has no voice for falls back to en-IN', () {
    expect(ttsLanguageToUse('or-IN', deviceHasVoice: false), 'en-IN');
    expect(ttsLanguageToUse('ur-IN', deviceHasVoice: false), ttsFallbackLocale);
    expect(ttsFallbackLocale, 'en-IN');
  });

  test('the read-aloud preference key is stable', () {
    expect(voiceReadAloudKey, 'monova.voice_read_aloud');
  });
}
