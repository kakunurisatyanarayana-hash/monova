import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/voice/voice_confirmation.dart';

void main() {
  group('parseVoiceAnswer', () {
    test('clear yes answers in English, Hindi and Telugu', () {
      for (final said in [
        'యెస్ సేవ్ చేయండి',
        'ఎస్ సేవ్ చేయండి',
        'యస్ సేవ్ చేయండి',
        'ఎస్ save చేయండి',
        'yes save చేయండి',
        'అవును, సేవ్ చేయండి',
        'Yes',
        'yes please',
        'ok',
        'Confirm',
        'haan',
        'हाँ',
        'avunu',
        'అవును',
        'సరే',
      ]) {
        expect(parseVoiceAnswer(said), VoiceAnswer.yes, reason: said);
      }
    });

    test('clear no answers, including phrases that contain yes-like words', () {
      for (final said in [
        'నో క్యాన్సిల్ చేయండి',
        'No',
        'cancel',
        'nahi',
        'వద్దు',
        'नहीं',
        'no thanks',
      ]) {
        expect(parseVoiceAnswer(said), VoiceAnswer.no, reason: said);
      }
    });

    test('a sentence with both kinds of word is unclear, so it is never saved by mistake', () {
      for (final said in ['yes no', 'no, not yes', "don't save"]) {
        expect(parseVoiceAnswer(said), VoiceAnswer.unclear, reason: said);
      }
    });

    test('anything else is unclear, so nothing is saved by mistake', () {
      for (final said in [
        'ఎస్',
        'ఎస్ సేవ్ చేయండి వద్దు',
        'should I save',
        'yes 200',
        'save?',
        'yes but change the name',
        'అవును వద్దు',
        '',
        'what is the total',
        'Ravi',
        'yesterday',
      ]) {
        expect(parseVoiceAnswer(said), VoiceAnswer.unclear, reason: said);
      }
    });
  });

  group('credit bill entry time', () {
    test('the entry time survives a save and load', () {
      final entered = DateTime(2026, 12, 16, 15, 4, 30);
      final bill = CreditBill(
        id: 'b1',
        date: DateTime(2026, 12, 16),
        billerName: 'Ravi',
        description: 'Added by voice',
        amountCents: 50000,
        finalCents: 50000,
        enteredAt: entered,
      );
      final back = CreditBill.fromJson(
        Map<String, dynamic>.from(bill.toJson()),
      );
      expect(back.enteredAt, entered);
      expect(back.date, DateTime(2026, 12, 16));
    });

    test('bills saved before times were recorded still load, with no time', () {
      final old = CreditBill.fromJson({
        'id': 'b2',
        'date': '2026-12-01T00:00:00.000',
        'billerName': 'Old',
        'description': '',
        'amountCents': 100,
        'finalCents': 100,
      });
      expect(old.enteredAt, isNull);
      expect(old.toJson().containsKey('enteredAt'), isFalse);
    });
  });
}
