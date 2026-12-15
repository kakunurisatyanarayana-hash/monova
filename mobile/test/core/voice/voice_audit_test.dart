import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:monova_app/core/voice/assistant_model.dart';
import 'package:monova_app/core/voice/voice_parser.dart';
import 'package:monova_app/core/voice/llm_command.dart';
import 'package:monova_app/core/voice/voice_session.dart';
import 'package:monova_app/core/voice/voice_actions.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/property_store.dart';

class _Model implements AssistantModel {
  int calls = 0;
  bool failReady = false, failRead = false;
  Future<VoiceCommand?>? pending;
  @override
  Future<bool> available() async {
    calls++;
    if (failReady) throw StateError('test');
    return true;
  }

  @override
  Future<VoiceCommand?> understand(String text, DateTime today) async {
    if (failRead) throw StateError('test');
    return pending ?? const VoiceCommand(action: VoiceAction.unknown);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final today = DateTime(2026, 12, 16);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'all ten documented multilingual command payloads match the parser exactly',
    () {
      final rows = jsonDecode(
        File('test/fixtures/voice_test_matrix.json').readAsStringSync(),
      ) as List;
      expect(rows, hasLength(10));
      for (final row in rows) {
        final c = parseVoice(row['command'], today: today);
        expect(c.toJson(), row['json'], reason: row['command']);
        expect(c.missing, row['missing'], reason: row['command']);
      }
    },
  );
  test(
    'known and incomplete local commands never call the optional model',
    () async {
      final model = _Model()..failReady = true;
      expect(
        (await understandVoice(
          'open customers',
          today: today,
          model: model,
        )).route,
        '/ledger',
      );
      expect(
        (await understandVoice(
          'show harvest',
          today: today,
          model: model,
        )).missing,
        ['day'],
      );
      expect(model.calls, 0);
      await understandVoice('spent -500 food', today: today, model: model);
      expect(model.calls, 0);
      await understandVoice('spent 12.345 food', today: today, model: model);
      expect(model.calls, 0);
    },
  );
  test('unknown input remains safe when model readiness or inference fails or times out', () async {
    for (final model in [
      _Model()..failReady = true,
      _Model()..failRead = true,
      _Model()..pending = Completer<VoiceCommand?>().future,
    ]) {
      final c = await understandVoice(
        'purple flying teapot',
        today: today,
        model: model,
        modelTimeout: const Duration(milliseconds: 5),
      );
      expect(c.action, VoiceAction.unknown);
    }
  });
  test('currency decimals, grouping and Indic digits keep exact paise', () {
    for (final sample in {
      'spent 125.50 on food': 12550,
      'spent .50 on food': 50,
      'spent 1,234.50 on food': 123450,
      'spent 1,00,000.25 on food': 10000025,
      'spent 1,234,567.89 on food': 123456789,
    }.entries) {
      expect(
        parseVoice(sample.key, today: today).amountPaise,
        sample.value,
        reason: sample.key,
      );
    }
  });
  test('negative and malformed amounts never become positive money writes', () {
    for (final text in [
      'spent -500 food',
      'spent minus 500 food',
      'spent 12.345 food',
      'spent 50,50 food',
    ]) {
      expect(
        parseVoice(text, today: today).action,
        VoiceAction.unknown,
        reason: text,
      );
    }
  });
  test(
    'model routes, nonfinite amounts and query parameters are validated',
    () {
      expect(
        parseModelReply(
          '{"action":"openScreen","route":"/settings?erase=true"}',
          today: today,
        ),
        isNull,
      );
      expect(
        parseModelReply(
          '{"action":"addIncome","amount_rupees":1e309}',
          today: today,
        ),
        isNull,
      );
    expect(parseModelReply('{"action":"addIncome","amount_rupees":1.005}',today:today),isNull);
    expect(parseModelReply('{"action":"addCustomerBill","customer":"Ravi","amount_rupees":500,"day":"tomorrow"}',today:today),isNull);
    expect(parseVoice('ఖర్చు మైనస్ 500',today:today).action,VoiceAction.unknown);
    expect(parseVoice('खर्च माइनस 500',today:today).action,VoiceAction.unknown);
      expect(parseModelReply('{"action":"moneyQuery"}', today: today), isNull);
      final c = parseModelReply(
        '{"action":"addSpending","amount_rupees":125.50,"category":"Food","description":"Lunch","day":"yesterday"}',
        today: today,
      )!;
      expect(c.toJson(), {
        'action': 'addSpending',
        'amount_paise': 12550,
        'category': 'Food',
        'description': 'Lunch',
        'day': '2026-12-15',
      });
    },
  );
  test(
    'a session delivers final speech once, even when native status repeats',
    () {
      final events = <String>[];
      final s = VoiceTranscriptSession(
        onText: (t, f) => events.add('$t:$f'),
        onError: events.add,
      );
      s.result('open', false);
      s.result('open customers', true);
      s.finish();
      s.result('old', true);
      s.fail('late error');
      expect(events, ['open:false', 'open customers:true']);
    },
  );
  test('cancelled and errored sessions never publish stale transcripts', () {
    final events = <String>[];
    final s = VoiceTranscriptSession(
      onText: (t, f) => events.add(t),
      onError: events.add,
    );
    s.fail('microphone blocked');
    s.finish();
    s.result('open settings', true);
    expect(events, ['microphone blocked']);
    final cancelled = VoiceTranscriptSession(
      onText: (t, f) => events.add(t),
      onError: events.add,
    );
    cancelled.cancel();
    cancelled.result('stale', true);
    expect(events, ['microphone blocked']);
  });
  test('planner refuses arbitrary routes and oversized allocations', () async {
    final farm = FarmStore(MemoryAgriStorage());
    final p = await planVoice(
      const VoiceCommand(action: VoiceAction.openScreen, route: '/not-a-route'),
      farm: farm,
      book: const PropertyBook(),
      today: today,
    );
    expect(p.route, isNull);
    expect(p.problem, isNotNull);
    final huge = await planVoice(
      const VoiceCommand(action: VoiceAction.addBags, bags: 1000000000),
      farm: farm,
      book: const PropertyBook(),
      today: today,
    );
    expect(huge.commit, isNull);
    expect(huge.problem, isNotNull);
  });
  test('customer bill preview makes no write; confirm preserves yesterday and zero interest', () async {
    final a = CreditAccount(
      id: 'voice-ravi',
      name: 'Ravi',
      phone: '',
      annualRatePercent: 0,
      compound: false,
      bills: const [],
      payments: const [],
    );
    var savedAccounts = [a];
    final c = parseVoice('Ravi ki ninna 500 add cheyyi', today: today);
    final p = await planVoice(
      c,
      farm: FarmStore(MemoryAgriStorage()),
      book: const PropertyBook(),
      today: today,
      credit: [a],
      reloadCredit: () async => [...savedAccounts],
      persistCredit: (updated) async {
        savedAccounts = updated;
      },
    );
    expect(savedAccounts.single.bills, isEmpty);
    expect(p.canConfirm, isTrue);
    expect(await p.commit!(), isNull);
    final saved = savedAccounts.single;
    expect(saved.bills.single.date, DateTime(2026, 12, 15));
    expect(saved.bills.single.finalCents, 50000);
    expect(saved.annualRatePercent, 0);
      expect(await p.commit!(),isNull);
      expect(savedAccounts.single.bills,hasLength(1));
  });
  test('rent confirmation merges fresh payments and retry cannot duplicate a receipt',()async {
    final tenant=Person(id:'person',name:'Ravi',createdAt:today);
    final stay=Tenancy(id:'stay',propertyId:'p',roomId:'r',personId:'person',bed:1,name:'Ravi',checkIn:DateTime(2026,12,1),rentCents:100000);
    final original=PropertyBook(properties:const[Property(id:'p',name:'Home',category:'PG')],rooms:const[Room(id:'r',propertyId:'p',number:'101')],persons:[tenant],tenancies:[stay]);
    var stored=original;
    final plan=await planVoice(VoiceCommand(action:VoiceAction.rentPayment,customerText:'Ravi',amountPaise:50000,day:today),farm:FarmStore(MemoryAgriStorage()),book:original,today:today,reloadProperty:()async=>stored,persistProperty:(book)async{stored=book;});
    expect(plan.canConfirm,isTrue);expect(stored.payments,isEmpty);
    stored=stored.copyWith(payments:[Payment(id:'other-receipt',propertyId:'p',kind:'rent',amountCents:10000,date:today)]);
    expect(await plan.commit!(),isNull);expect(stored.payments,hasLength(2));expect(stored.payments.first.id,'other-receipt');
    expect(await plan.commit!(),isNull);expect(stored.payments,hasLength(2));
  });

}
