import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/entry_store.dart';
import 'package:monova_app/core/property_store.dart';
import 'package:monova_app/core/voice/voice_actions.dart';
import 'package:monova_app/core/voice/voice_parser.dart';

void main() {
  final today = DateTime(2026, 12, 1);

  VoiceCommand parse(String text) => parseVoice(text, today: today);

  group('spending phrases', () {
    for (final phrase in [
      'spent 500 on food',
      'paid 300 for petrol',
      'bought medicine 500',
      'kharcha 500 food',
    ]) {
      test('"$phrase" is a spending entry', () {
        expect(parse(phrase).action, VoiceAction.addSpending, reason: phrase);
      });
    }

    test('"food 500" defaults to spending in Food', () {
      final c = parse('food 500');
      expect(c.action, VoiceAction.addSpending);
      expect(c.amountPaise, 50000);
      expect(c.category, 'Food');
    });

    test('"paid 300 for petrol" is spending in Transport, with the description kept', () {
      final c = parse('paid 300 for petrol');
      expect(c.action, VoiceAction.addSpending);
      expect(c.amountPaise, 30000);
      expect(c.category, 'Transport');
      expect(c.description, 'Petrol');
    });

    test('"spent 500 on food" is Food with the description Food', () {
      final c = parse('spent 500 on food');
      expect(c.category, 'Food');
      expect(c.description, 'Food');
      expect(c.missing, isEmpty);
    });

    test('an unmatched word goes to Other and is kept as the description', () {
      final c = parse('spent 700 on tyre repair');
      expect(c.action, VoiceAction.addSpending);
      expect(c.category, 'Other');
      expect(c.description, 'Tyre repair');
    });

    test('a bare currency amount with a category word is spending', () {
      final c = parse('₹500 medicine');
      expect(c.action, VoiceAction.addSpending);
      expect(c.amountPaise, 50000);
      expect(c.category, 'Healthcare');
    });

    test('Hindi romanised spending word', () {
      final c = parse('kharcha 300 dawai');
      expect(c.action, VoiceAction.addSpending);
      expect(c.category, 'Healthcare');
      expect(c.amountPaise, 30000);
    });
  });

  group('income phrases', () {
    for (final phrase in [
      'received 20000 salary',
      'got 5000 from rent income',
      'income 1500 freelance',
      'earned 800 from business',
      'mila 5000 salary',
    ]) {
      test('"$phrase" is an income entry', () {
        expect(parse(phrase).action, VoiceAction.addIncome, reason: phrase);
      });
    }

    test('"received 20000 salary" is Salary', () {
      final c = parse('received 20000 salary');
      expect(c.amountPaise, 2000000);
      expect(c.category, 'Salary');
      expect(c.description, 'Salary');
    });

    test('"got 5000 from rent income" is Rental income, not rent payment', () {
      final c = parse('got 5000 from rent income');
      expect(c.action, VoiceAction.addIncome);
      expect(c.category, 'Rental income');
      expect(c.amountPaise, 500000);
    });

    test('"income 1500 freelance" is Freelance income', () {
      final c = parse('income 1500 freelance');
      expect(c.category, 'Freelance income');
      expect(c.amountPaise, 150000);
    });

    test('an income word with no matching category is Other income', () {
      final c = parse('received 900 gift');
      expect(c.action, VoiceAction.addIncome);
      expect(c.category, 'Other income');
      expect(c.description, 'Gift');
    });
  });

  group('amount forms', () {
    test('₹ sign', () => expect(parse('spent ₹500 on food').amountPaise, 50000));
    test('comma grouping', () => expect(parse('1,500 rupees groceries').amountPaise, 150000));
    test('Indian comma grouping', () => expect(parse('spent 1,00,000 on business').amountPaise, 10000000));
    test('rs prefix', () => expect(parse('spent rs 250 on food').amountPaise, 25000));
    test('k suffix', () => expect(parse('spent 2k on food').amountPaise, 200000));
    test('number words', () => expect(parse('spent five hundred on food').amountPaise, 50000));
    test('a rupees word is never a category or a description', () {
      final c = parse('1,500 rupees groceries');
      expect(c.category, 'Groceries');
      expect(c.description, 'Groceries');
    });
  });

  group('kind is decided by the words', () {
    test('a plain "paid" with a name stays an advance (existing command)', () {
      final c = parse('Ravi paid 5000 advance');
      expect(c.action, VoiceAction.advance);
      expect(c.amountPaise, 500000);
    });

    test('an advance with no money verb stays an advance', () {
      expect(parse('Ravi ki 5000 advance ichanu').action, VoiceAction.advance);
    });

    test('a rent payment for a tenant stays a rent payment', () {
      expect(parse('Kiran rent 6000 paid today').action, VoiceAction.rentPayment);
    });

    test('a bag count is never a money entry', () {
      expect(parse('Ravi 50 bags paddy').action, VoiceAction.addBags);
    });

    test('yesterday is kept as the day', () {
      final c = parse('spent 400 on food yesterday');
      expect(c.day, DateTime(2026, 11, 30));
    });
  });

  group('money questions', () {
    test('how much did I spend this month', () {
      final c = parse('how much did I spend this month');
      expect(c.action, VoiceAction.moneyQuery);
      expect(c.moneyQuestion, MoneyQuestion.spent);
    });

    test('what is my income this month', () {
      final c = parse('what is my income this month');
      expect(c.action, VoiceAction.moneyQuery);
      expect(c.moneyQuestion, MoneyQuestion.income);
    });

    test('how much is left', () {
      final c = parse('how much is left');
      expect(c.action, VoiceAction.moneyQuery);
      expect(c.moneyQuestion, MoneyQuestion.left);
    });

    test('a pending question about a customer is not a money question', () {
      expect(parse("Ravi's total pending amount entha?").action, VoiceAction.pendingQuery);
    });
  });

  group('moneyAnswer', () {
    final entries = [
      MoneyEntry(id: '1', income: true, title: 'Salary', category: 'Salary', cents: 5000000, date: DateTime(2026, 12, 1)),
      MoneyEntry(id: '2', income: false, title: 'Food', category: 'Food', cents: 1200000, date: DateTime(2026, 12, 3)),
      MoneyEntry(id: '3', income: false, title: 'Petrol', category: 'Transport', cents: 300000, date: DateTime(2026, 12, 4)),
      // November is not this month.
      MoneyEntry(id: '4', income: false, title: 'Old', category: 'Food', cents: 999900, date: DateTime(2026, 11, 20)),
    ];

    test('spent lists the total and the top categories', () {
      expect(
        moneyAnswer(MoneyQuestion.spent, entries, today),
        'You spent ₹15,000.00 in December 2026. Top: Food ₹12,000.00, Transport ₹3,000.00.',
      );
    });

    test('income', () {
      expect(moneyAnswer(MoneyQuestion.income, entries, today), 'Income in December 2026: ₹50,000.00.');
    });

    test('left is income minus spending', () {
      expect(
        moneyAnswer(MoneyQuestion.left, entries, today),
        'Left in December 2026: ₹35,000.00 (income ₹50,000.00, spent ₹15,000.00).',
      );
    });

    test('over budget says so', () {
      final over = [
        MoneyEntry(id: '5', income: false, title: 'Rent', category: 'Housing', cents: 800000, date: DateTime(2026, 12, 2)),
      ];
      expect(
        moneyAnswer(MoneyQuestion.left, over, today),
        'Over budget in December 2026 by ₹8,000.00 (income ₹0.00, spent ₹8,000.00).',
      );
    });

    test('no entries this month', () {
      expect(moneyAnswer(MoneyQuestion.spent, const [], today), 'Nothing spent in December 2026 yet.');
      expect(moneyAnswer(MoneyQuestion.income, const [], today), 'No income recorded in December 2026 yet.');
    });
  });

  group('planVoice for money', () {
    Future<VoicePlan> planFor(String text, {List<MoneyEntry>? entries}) {
      return planVoice(
        parse(text),
        farm: FarmStore(MemoryAgriStorage()),
        book: const PropertyBook(),
        today: today,
        entries: entries,
      );
    }

    test('a spending entry previews and saves only on commit', () async {
      final plan = await planFor('spent 500 on food');
      expect(plan.problem, isNull);
      expect(plan.canConfirm, isTrue);
      expect(plan.preview.join('\n'), contains('Category: Food'));
      expect(plan.savedText, 'Saved ₹500.00 spending in Food.');
    });

    test('a money question answers from the given entries', () async {
      final plan = await planFor('how much did I spend this month', entries: [
        MoneyEntry(id: '1', income: false, title: 'Food', category: 'Food', cents: 50000, date: DateTime(2026, 12, 2)),
      ]);
      expect(plan.answer, 'You spent ₹500.00 in December 2026. Top: Food ₹500.00.');
      expect(plan.canConfirm, isFalse);
    });
  });
}
