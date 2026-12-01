import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/voice/app_screens.dart';
import 'package:monova_app/core/voice/assistant_model.dart';
import 'package:monova_app/core/voice/llm_command.dart';
import 'package:monova_app/core/voice/voice_parser.dart';

void main() {
  final today = DateTime(2026, 12, 1);

  test('the instructions list every screen route and the allowed actions', () {
    final prompt = buildAssistantPrompt('open rooms', today);
    for (final (_, route, _) in appScreens) {
      expect(prompt, contains(route));
    }
    expect(prompt, contains('"addBags"'));
    expect(prompt, contains('2026-12-01'));
    expect(prompt, contains('Sentence: open rooms'));
  });

  test('a valid screen reply opens that screen', () {
    final c = parseModelReply('{"action": "openScreen", "route": "/property"}', today: today);
    expect(c?.action, VoiceAction.openScreen);
    expect(c?.route, '/property');
    expect(c?.screenLabel, 'Properties and rooms');
  });

  test('a screen route that is not in the app is refused', () {
    expect(parseModelReply('{"action": "openScreen", "route": "/made-up"}', today: today), isNull);
  });

  test('an advance reply is converted to paise and the day is resolved', () {
    final c = parseModelReply(
      '```json\n{"action": "advance", "customer": "Ravi", "amount_rupees": 5000, "day": "yesterday"}\n```',
      today: today,
    );
    expect(c?.action, VoiceAction.advance);
    expect(c?.customerText, 'Ravi');
    expect(c?.amountPaise, 500000);
    expect(c?.day, DateTime(2026, 11, 30));
  });

  test('bags and crop are read from the reply', () {
    final c = parseModelReply(
      '{"action": "addBags", "customer": "Suresh", "crop": "Cotton", "field": "North", "bags": 50, "day": "today"}',
      today: today,
    );
    expect(c?.bags, 50);
    expect(c?.cropText, 'Cotton');
    expect(c?.fieldText, 'North');
    expect(c?.day, today);
  });

  test('a fractional bag count or unknown action is refused, not guessed', () {
    expect(parseModelReply('{"action": "addBags", "bags": 2.5}', today: today)?.bags, isNull);
    expect(parseModelReply('{"action": "deleteEverything"}', today: today), isNull);
    expect(parseModelReply('{"action": "unknown"}', today: today), isNull);
  });

  test('a reply with no JSON at all is refused', () {
    expect(parseModelReply('Sure! Here you go.', today: today), isNull);
    expect(parseModelReply('{broken', today: today), isNull);
  });

  test('the adapter asks the engine and returns its checked answer', () async {
    final assistant = LocalLlmAssistant(_FakeLlm('{"action": "vacancyQuery", "sharing": 3}'));
    expect(await assistant.available(), isTrue);
    final c = await understandVoice('which 3 sharing rooms are free', today: today, model: assistant);
    expect(c.action, VoiceAction.vacancyQuery);
    expect(c.sharing, 3);
  });

  test('when the engine is not ready, the rules are used', () async {
    final assistant = LocalLlmAssistant(_FakeLlm('', isReady: false));
    final c = await understandVoice('open rooms', today: today, model: assistant);
    expect(c.route, '/property');
  });
}

class _FakeLlm implements LocalLlm {
  _FakeLlm(this.reply, {this.isReady = true});
  final String reply;
  final bool isReady;

  @override
  Future<bool> ready() async => isReady;

  @override
  Future<String> complete(String prompt) async => reply;
}
