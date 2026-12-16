import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/voice/app_screens.dart';
import 'package:monova_app/core/voice/local_commands.dart';
import 'package:monova_app/services/firebase_voice.dart';

void main() {
  test('GST transcription, amount, rate and mode remain unambiguous', () {
    for (final phrase in [
      'calculate GST 18% oni 1000 exclusive',
      'GST 18 percent on 1000',
      '1000 at 18% GST',
    ]) {
      expect(localGst(phrase), {
        'amount': 1000,
        'gstRate': 18,
        'mode': 'exclusive',
      });
    }
    expect(localGst('GST 5% on 250.75 inclusive'), {
      'amount': 250.75,
      'gstRate': 5,
      'mode': 'inclusive',
    });
    for (final phrase in [
      'GST 18%',
      'GST 18% on -1000',
      'GST 18% on 1000 and 500',
      'GST 18% Ravi 1000',
      'GST 18% on 1000.456',
      'GST 18 on 1000',
    ]) {
      expect(localGst(phrase), isNull, reason: phrase);
    }
  });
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
