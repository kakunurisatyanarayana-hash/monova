import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:monova_app/core/voice/voice_input.dart';
import 'package:monova_app/core/voice/voice_speak.dart';
import 'package:monova_app/features/voice/voice_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Mic implements VoiceInput {
  void Function(String, bool)? emit;
  bool fail = false;
  @override
  bool get supported => true;
  @override
  Future<bool> init() async => true;
  @override
  Future<List<String>> locales() async => ['en-IN', 'te-IN', 'hi-IN'];
  @override
  Future<void> stop() async {}
  @override
  Future<void> listen({
    required String localeId,
    required void Function(String, bool) onText,
    required void Function(String) onError,
  }) async {
    if (fail) throw StateError('test mic');
    emit = onText;
  }
}

class _Speaker extends VoiceSpeaker {
  final spoken = <String>[];
  int stops = 0;
  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> speak(String text, {String langCode = 'en'}) async {
    spoken.add(text);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'monova.mic_explained': true}));
  testWidgets(
    'microphone start failure returns to editable text instead of stuck listening',
    (tester) async {
      final mic = _Mic()..fail = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceSheet(input: mic, speaker: _Speaker()),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.mic));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.mic), findsOneWidget);
      expect(find.byIcon(Icons.stop), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'typing supersedes speech, and stale callbacks cannot replace the edit',
    (tester) async {
      final mic = _Mic();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceSheet(input: mic, speaker: _Speaker()),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.mic));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byIcon(Icons.graphic_eq), findsOneWidget);
      mic.emit!('open rooms', false);
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'open settings');
      await tester.pump();
      mic.emit!('old final transcript', true);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'open settings',
      );
    },
  );
  testWidgets('missing router keeps the sheet and reports an error', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VoiceSheet(input: _Mic(), speaker: _Speaker()),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'open rooms');
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    expect(find.byType(VoiceSheet), findsOneWidget);
    expect(find.text('open rooms'), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'real GoRouter receives the allowed destination and navigation reply survives sheet disposal',
    (tester) async {
      final speaker = _Speaker();
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: TextButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => VoiceSheet(input: _Mic(), speaker: speaker),
                ),
                child: const Text('Mic'),
              ),
            ),
          ),
          GoRoute(
            path: '/property',
            builder: (_, __) =>
                const Scaffold(body: Text('Property destination')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.tap(find.text('Mic'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'open rooms');
      await tester.tap(find.text('Check'));
      await tester.pumpAndSettle();
      expect(find.text('Property destination'), findsOneWidget);
      expect(find.byType(VoiceSheet), findsNothing);
      expect(speaker.spoken, ['Opening Properties and rooms.']);
      expect(speaker.stops, 0);
    },
  );
  testWidgets(
    'closing or backgrounding invalidates callbacks without setState after dispose',
    (tester) async {
      final mic = _Mic();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceSheet(input: mic, speaker: _Speaker()),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.mic));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byIcon(Icons.graphic_eq), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      mic.emit!('old words', true);
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      mic.emit!('late words', true);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(tester.takeException(), isNull);
    },
  );
}
