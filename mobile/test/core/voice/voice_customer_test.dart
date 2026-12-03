import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/property_store.dart';
import 'package:monova_app/core/voice/voice_actions.dart';
import 'package:monova_app/core/voice/voice_parser.dart';

CreditAccount account(String id, String name, {bool iOwe = false}) => CreditAccount(
  id: id,
  name: name,
  phone: '',
  annualRatePercent: 0,
  compound: false,
  bills: const [],
  payments: const [],
  iOwe: iOwe,
);

void main() {
  final today = DateTime(2026, 12, 1);
  VoiceCommand parse(String text) => parseVoice(text, today: today);

  group('add to a customer account parses', () {
    final cases = <String, (String, int)>{
      'Satyanarayana ki 500 add cheyyi': ('Satyanarayana', 50000),
      'Satyanarayana ki 500 ichhi': ('Satyanarayana', 50000),
      'Satyanarayana ku 500 pettu': ('Satyanarayana', 50000),
      'satyanarayanaki 500 add': ('Satyanarayana', 50000),
      'సత్యనారాయణకి 500 యాడ్ చేయి': ('సత్యనారాయణ', 50000),
      'Satyanarayana ko 500 add karo': ('Satyanarayana', 50000),
      'Satyanarayana ke khate mein 500 likho': ('Satyanarayana', 50000),
      'add 500 to Satyanarayana': ('Satyanarayana', 50000),
      'Satyanarayana 500 add': ('Satyanarayana', 50000),
      'Satyanarayana owes 500 more': ('Satyanarayana', 50000),
      'Satyanarayana 500 rupees add': ('Satyanarayana', 50000),
      'add 1,500 to Satyanarayana': ('Satyanarayana', 150000),
    };
    cases.forEach((sentence, expected) {
      test('"$sentence"', () {
        final c = parse(sentence);
        expect(c.action, VoiceAction.addCustomerBill, reason: sentence);
        expect(c.customerText, expected.$1, reason: sentence);
        expect(c.amountPaise, expected.$2, reason: sentence);
        expect(c.missing, isEmpty, reason: sentence);
      });
    });

    test('the add words are never the name', () {
      for (final sentence in ['add 500 to Satyanarayana', 'Satyanarayana ki 500 add cheyyi', 'Satyanarayana ko 500 add karo']) {
        expect(parse(sentence).customerText, isNot(anyOf('Add', 'Ki', 'Ko', 'Cheyyi', 'Karo', 'Ku')), reason: sentence);
      }
    });
  });

  group('money commands are not taken by the customer add', () {
    final spending = {
      'spent 500 on food': VoiceAction.addSpending,
      'paid 300 for petrol': VoiceAction.addSpending,
      'kharcha 500 food': VoiceAction.addSpending,
      'bought medicine 500': VoiceAction.addSpending,
      'received 5000 salary': VoiceAction.addIncome,
      'mila 5000 salary': VoiceAction.addIncome,
      'food 500': VoiceAction.addSpending,
    };
    spending.forEach((sentence, action) {
      test('"$sentence" keeps its money action', () {
        expect(parse(sentence).action, action, reason: sentence);
      });
    });

    test('"add 500 spent on food" is spending, not a customer bill', () {
      expect(parse('add 500 spent on food').action, VoiceAction.addSpending);
    });
  });

  group('matchNameIndexes', () {
    test('exact match wins over partial matches, ignoring case and spaces', () {
      expect(matchNameIndexes(['Satyanarayana Rao', 'Satyanarayana'], 'satyanarayana'), [1]);
      expect(matchNameIndexes(['Satya Narayana', 'Ravi'], 'satyanarayana'), [0]);
    });

    test('partial word match returns every match', () {
      expect(matchNameIndexes(['Satyanarayana Rao', 'Satyanarayana Kumar', 'Ravi'], 'satyan'), [0, 1]);
    });

    test('no match and empty input return nothing', () {
      expect(matchNameIndexes(['Ravi'], 'Satyanarayana'), isEmpty);
      expect(matchNameIndexes(['Ravi'], '  '), isEmpty);
    });
  });

  group('plan outcomes for add to a customer account', () {
    Future<VoicePlan> planFor(String sentence, List<CreditAccount> accounts) => planVoice(
      parse(sentence),
      farm: FarmStore(MemoryAgriStorage()),
      book: const PropertyBook(),
      today: today,
      credit: accounts,
    );

    test('one match: shows the amount and the account to confirm', () async {
      final plan = await planFor('Satyanarayana ki 500 add', [account('a1', 'Satyanarayana Rao'), account('a2', 'Ravi')]);
      expect(plan.problem, isNull);
      expect(plan.preview.single, contains('Satyanarayana Rao'));
      expect(plan.preview.single, contains('500'));
      expect(plan.canConfirm, isTrue);
    });

    test('several matches: lists them, asks for the full name, and cannot confirm', () async {
      final plan = await planFor('Satyanarayana ki 500 add', [
        account('a1', 'Satyanarayana Rao'),
        account('a2', 'Satyanarayana Kumar'),
      ]);
      expect(plan.problem, contains('Satyanarayana Rao'));
      expect(plan.problem, contains('Satyanarayana Kumar'));
      expect(plan.problem, contains('Say the full name'));
      expect(plan.commit, isNull);
      expect(plan.canConfirm, isFalse);
    });

    test('no match: says to add the customer first, and changes nothing', () async {
      final plan = await planFor('Satyanarayana ki 500 add', [account('a2', 'Ravi')]);
      expect(plan.problem, 'No customer called Satyanarayana. Add the customer first in Customers.');
      expect(plan.commit, isNull);
      expect(plan.canConfirm, isFalse);
    });

    test('an account the user owes is not a customer for this command', () async {
      final plan = await planFor('Satyanarayana ki 500 add', [account('a1', 'Satyanarayana', iOwe: true)]);
      expect(plan.problem, contains('account you owe'));
      expect(plan.commit, isNull);
    });
  });
}
