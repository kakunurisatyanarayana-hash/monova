import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/voice/voice_parser.dart';

void main() {
  final today = DateTime(2026, 12, 4);
  VoiceCommand parse(String text) => parseVoice(text, today: today);

  group('asking a customer\'s total', () {
    test('English: "Ravi total bill how much" asks Ravi\'s balance', () {
      final c = parse('Ravi total bill how much');
      expect(c.action, VoiceAction.customerBalance);
      expect(c.customerText, 'Ravi');
    });

    test('Telugu script: "కల్పన టోటల్ బిల్ ఎంతయింది" asks the customer\'s total', () {
      final c = parse('కల్పన టోటల్ బిల్ ఎంతయింది');
      expect(c.action, VoiceAction.customerBalance);
      expect(c.customerText, 'కల్పన');
    });

    test('a balance word is never part of the name', () {
      expect(parse('Ravi balance').customerText, 'Ravi');
    });

    test('a sentence with an amount still adds, it does not ask', () {
      final c = parse('Ravi 500 add');
      expect(c.action, VoiceAction.addCustomerBill);
    });

    test('a balance question with no name is not a customer question', () {
      expect(parse('total bill how much').action, isNot(VoiceAction.customerBalance));
    });
  });
}
