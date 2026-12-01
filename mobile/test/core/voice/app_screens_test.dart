import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/voice/app_screens.dart';
import 'package:monova_app/core/voice/assistant_model.dart';
import 'package:monova_app/core/voice/voice_parser.dart';

void main() {
  test('every screen the assistant can open has a route in the app router', () {
    final router = File('lib/app/router.dart').readAsStringSync();
    for (final (label, route, _) in appScreens) {
      expect(router.contains("path: '$route'"), isTrue, reason: '$label ($route) is not in lib/app/router.dart');
    }
  });

  test('a screen name opens its screen', () {
    expect(findAppScreen(['home']), ('Home', '/home'));
    expect(findAppScreen(['tax']), ('Income tax', '/tools/tax'));
    expect(findAppScreen(['labour']), ('Labour', '/farm/labour'));
  });

  test('an answer from a model is used when the model is available', () async {
    final c = await understandVoice('anything', today: DateTime(2026, 12, 1), model: _FakeModel(
      const VoiceCommand(action: VoiceAction.openScreen, route: '/tools/gst', screenLabel: 'GST calculator'),
    ));
    expect(c.route, '/tools/gst');
  });

  test('without a model, or when the model says unknown, the rules are used', () async {
    final none = await understandVoice('open rooms', today: DateTime(2026, 12, 1));
    expect(none.route, '/property');

    final unsure = await understandVoice('open rooms', today: DateTime(2026, 12, 1),
        model: _FakeModel(const VoiceCommand(action: VoiceAction.unknown)));
    expect(unsure.route, '/property');
  });
}

class _FakeModel implements AssistantModel {
  _FakeModel(this.answer);
  final VoiceCommand answer;

  @override
  Future<bool> available() async => true;

  @override
  Future<VoiceCommand?> understand(String text, DateTime today) async => answer;
}
