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

  test('reply language follows speech without changing menu preferences', () {
    expect(voiceReplyLanguage('రవి బాకీ ఎంత', 'en-IN'), AppLang.te);
    expect(voiceReplyLanguage('Ravi ki 500 add cheyyi', 'en-IN'), AppLang.te);
    expect(voiceReplyLanguage('Ravi total bill', 'te_IN'), AppLang.te);
    expect(voiceReplyLanguage('Ravi total bill', 'en-IN'), AppLang.en);
    expect(voiceReplyLanguage('open customers', 'hi-IN'), AppLang.hi);
  });

  test('the read-aloud preference key is stable', () {
    expect(voiceReadAloudKey, 'monova.voice_read_aloud');
  });
}
