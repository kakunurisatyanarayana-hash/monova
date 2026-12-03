import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/voice/voice_input.dart';

void main() {
  test('the recognition locale follows the app language', () {
    expect(speechLocaleFor('en'), 'en-IN');
    expect(speechLocaleFor('hi'), 'hi-IN');
    expect(speechLocaleFor('te'), 'te-IN');
    expect(speechLocaleFor('xx'), 'en-IN');
  });

  test('the device locale is used when present, otherwise en-IN, otherwise the first one', () {
    expect(pickSpeechLocale(['te-IN', 'hi-IN', 'en-IN'], 'hi-IN'), 'hi-IN');
    expect(pickSpeechLocale(['hi_IN', 'en_IN'], 'hi-IN'), 'hi_IN');
    expect(pickSpeechLocale(['en-US', 'en-IN'], 'te-IN'), 'en-IN');
    expect(pickSpeechLocale(['en-US', 'fr-FR'], 'te-IN'), 'en-US');
    expect(pickSpeechLocale(const [], 'te-IN'), isNull);
  });
}
