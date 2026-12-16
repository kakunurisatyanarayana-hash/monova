import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/voice/app_screens.dart';
import 'package:monova_app/core/voice/local_commands.dart';
import 'package:monova_app/services/firebase_voice.dart';

void main() {
  test('all modules resolve with each supported language opener', () {
    const verbs = [
      'open',
      'खोलो',
      'తెరువు',
      'খুলুন',
      'उघडा',
      'திற',
      'ತೆರೆಯಿರಿ',
      'തുറക്കുക',
      'ખોલો',
      'ਖੋਲ੍ਹੋ',
      'ଖୋଲନ୍ତୁ',
      'کھولیں',
      'খোলক',
    ];
    expect(verbs.length, AppLang.values.length);
    for (final verb in verbs) {
      for (final (title, path, _) in appScreens) {
        expect(spokenScreen('$title $verb'), path, reason: '$title $verb');
      }
    }
  });
  test('only generic commands can reach the free tier', () {
    for (final phrase in [
      'add Satya customer',
      'Ravi 500 add',
      'OTP 123456',
      'calculate GST 1234567891234567',
      'password 1234',
      'add vendor Nara',
      'मेरी पिन 1234',
      'అజయ్ 500',
      'calculate GST 1000 for Alice',
    ]) {
      expect(safeVoicePrompt(phrase), false, reason: phrase);
    }
    for (final phrase in [
      'calculate GST 18 percent on 1000 exclusive',
      '1000 మీద 18 జీఎస్టీ లెక్కించు',
      '1000 पर 18 प्रतिशत जीएसटी जोड़ो',
      'EMI 500000 at 10 for 24 months',
    ]) {
      expect(safeVoicePrompt(phrase), true, reason: phrase);
    }
  });
  test('AI tool schema covers each screen and keeps record lookup local', () {
    final tools = firebaseVoiceTools();
    expect(tools.any((t) => t.name == 'search_app'), false);
    final nav =
        tools
                .singleWhere((t) => t.name == 'navigate_to_screen')
                .toJson()['parameters']
            as Map;
    final properties = nav['properties'] as Map;
    expect(properties.containsKey('id'), false);
    expect(
      properties['route']['enum'],
      containsAll(appScreens.map((s) => s.$2)),
    );
  });
}
