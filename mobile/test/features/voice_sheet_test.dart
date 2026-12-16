import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_hierarchy.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/voice/voice_input.dart';
import 'package:monova_app/core/voice/voice_speak.dart';
import 'package:monova_app/features/voice/voice_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A microphone that returns fixed words, so the sheet can be tested without a phone.
class FakeVoice implements VoiceInput {
  FakeVoice(this.words, {this.isSupported = true});
  final String words;
  final bool isSupported;
  void Function(String, bool)? _onText;

  @override
  bool get supported => isSupported;
  @override
  Future<bool> init() async => true;
  @override
  Future<void> listen({
    required String localeId,
    required void Function(String text, bool finalResult) onText,
    required void Function(String message) onError,
  }) async {
    _onText = onText;
    onText(words, true);
  }

  @override
  Future<void> stop() async {}
  @override
  Future<List<String>> locales() async => const ['te-IN', 'hi-IN', 'en-IN'];
}

class _SilentSpeaker extends VoiceSpeaker {
  final replies = <(String, String)>[];
  @override
  Future<void> stop() async {}
  @override
  Future<void> speak(String text, {String langCode = 'en'}) async { replies.add((text,langCode)); }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'monova.mic_explained': true}));

  testWidgets('one mic tap checks mixed speech and prompts before creating', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: VoiceSheet(
      reloadCredit: () async => [], persistCredit: (_) async => fail('No save without confirmation'),
      autoStart: true, input: FakeVoice('add 100rs to Lingaiah customer'), speaker: _SilentSpeaker(),
      farm: FarmStore(MemoryAgriStorage()),
    ))));
    await tester.pumpAndSettle();
    expect(find.textContaining('Create this customer'), findsOneWidget);
    expect(find.text('Confirm'), findsOneWidget);
    expect(find.text('Check'), findsNothing);
  });

  testWidgets('Telugu speech with English menus gives a spoken Telugu review', (tester) async {
    final speaker = _SilentSpeaker();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: VoiceSheet(
      reloadCredit: () async => [], persistCredit: (_) async => fail('unexpected save'),
      autoStart: true, input: FakeVoice('కస్టమర్ Sita కి Rs.75 add చేయండి'),
      speaker: speaker, farm: FarmStore(MemoryAgriStorage()),
    ))));
    await tester.pumpAndSettle();
    expect(speaker.replies.single.$2, 'te');
    expect(speaker.replies.single.$1, contains('వడ్డీ లేకుండా'));
    expect(find.textContaining('వడ్డీ లేకుండా'), findsOneWidget);
    expect(find.text('Speak or type'), findsWidgets);
  });

  testWidgets('saved speech locale drives the next session, even for Latin input', (tester) async {
    SharedPreferences.setMockInitialValues({'monova.voice.speechLocale':'te-IN', 'monova.mic_explained': true});
    final speaker = _SilentSpeaker();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: VoiceSheet(
      reloadCredit: () async => [], persistCredit: (_) async => fail('unexpected save'),
      autoStart: true, input: FakeVoice('add 100rs to Lingaiah customer'),
      speaker: speaker, farm: FarmStore(MemoryAgriStorage()),
    ))));
    await tester.pumpAndSettle();
    expect(speaker.replies.single.$2, 'te');
    expect(speaker.replies.single.$1, contains('వడ్డీ లేకుండా'));
    expect(find.text('నిర్ధారించు'), findsOneWidget);
  });

  testWidgets('Telugu balance and read again use the same locale', (tester) async {
    final speaker = _SilentSpeaker();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: VoiceSheet(
      reloadCredit: () async => [const CreditAccount(id: 'one', name:'రవి', phone:'', annualRatePercent:0, compound:false, bills:[], payments:[])],
      autoStart: true, input: FakeVoice('రవి టోటల్ బిల్ ఎంత'), speaker: speaker,
      farm: FarmStore(MemoryAgriStorage()),
    ))));
    await tester.pumpAndSettle();
    expect(speaker.replies.single, ('రవి బాకీ ఏమీ లేదు.', 'te'));
    await tester.ensureVisible(find.text(translatedLabel('voice_read_again', AppLang.te)));
    await tester.tap(find.text(translatedLabel('voice_read_again', AppLang.te)));
    await tester.pumpAndSettle();
    expect(speaker.replies, [('రవి బాకీ ఏమీ లేదు.', 'te'),('రవి బాకీ ఏమీ లేదు.', 'te')]);
  });

  Future<FarmStore> farmWithRavi() async {
    final store = FarmStore(MemoryAgriStorage());
    await store.saveCustomers(const [Customer(id: 'c1', name: 'Ravi')]);
    await store.saveFields(const [Field(id: 'f1', customerId: 'c1', name: 'Ravi')]);
    await store.savePeriods([
      CropPeriod(
        id: 'p1',
        customerId: 'c1',
        fieldId: 'f1',
        crop: 'Paddy',
        startDate: DateTime(2026, 11, 1),
        lots: [newLot(id: 'l1', lotNumber: '1', lotDate: DateTime(2026, 11, 20), bagCount: 10)],
      ),
    ]);
    return store;
  }

  testWidgets('speech fills the text box, the preview waits for Confirm, and nothing saves before it', (tester) async {
    final store = await farmWithRavi();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: VoiceSheet(
          speaker: _SilentSpeaker(),
          input: FakeVoice('Ravi ki today 50 bags paddy field Ravi lo add'),
          farm: store,
          today: DateTime(2026, 12, 1),
        ),
      ),
    ));

    await tester.tap(find.byIcon(Icons.mic));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ravi ki today 50 bags'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Check'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text('Please check before saving:'), findsOneWidget);
    expect(find.textContaining('Customer: Ravi'), findsOneWidget);
    // The entry is only previewed: the lot count has not changed.
    await tester.runAsync(() async {
      expect((await store.periods()).single.lots, hasLength(1));
    });
  });

  testWidgets('a question is shown when the crop is missing, and no Confirm button is offered', (tester) async {
    final store = await farmWithRavi();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: VoiceSheet(
          speaker: _SilentSpeaker(),
          input: FakeVoice('Ravi ki today 50 bags field Ravi lo add'),
          farm: store,
          today: DateTime(2026, 12, 1),
        ),
      ),
    ));
    await tester.tap(find.byIcon(Icons.mic));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Check'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text('I need a little more:'), findsOneWidget);
    expect(find.textContaining('Which crop'), findsOneWidget);
    expect(find.text('Confirm'), findsNothing);
  });

  testWidgets('without a microphone the sheet says so, hides the mic, and typing still works', (tester) async {
    final store = await farmWithRavi();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: VoiceSheet(
          speaker: _SilentSpeaker(),
          input: FakeVoice('', isSupported: false),
          farm: store,
          today: DateTime(2026, 12, 1),
        ),
      ),
    ));
    expect(find.byIcon(Icons.mic), findsNothing);
    expect(find.textContaining('Type your entry instead'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Ravi ki today 50 bags paddy field Ravi lo add');
    await tester.runAsync(() async {
      await tester.tap(find.text('Check'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(find.text('Please check before saving:'), findsOneWidget);
  });

  testWidgets('Confirm saves the entry, says what was saved, and refreshes the app', (tester) async {
    final store = await farmWithRavi();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: VoiceSheet(
          speaker: _SilentSpeaker(),
          input: FakeVoice('Ravi ki today 50 bags paddy field Ravi lo add'),
          farm: store,
          today: DateTime(2026, 12, 1),
        ),
      ),
    ));
    await tester.tap(find.byIcon(Icons.mic));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Check'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    await tester.ensureVisible(find.text('Confirm'));
    await tester.runAsync(() async {
      await tester.tap(find.text('Confirm'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    // Let the refresh timer (250 ms) run inside the test.
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const ValueKey('voice-saved')), findsOneWidget);
    expect(find.textContaining('Saved 50 bags for Ravi, Paddy, lot 2'), findsOneWidget);
    expect(find.text('Confirm'), findsNothing);
    await tester.runAsync(() async {
      expect((await store.periods()).single.lots, hasLength(2));
    });
  });
}
