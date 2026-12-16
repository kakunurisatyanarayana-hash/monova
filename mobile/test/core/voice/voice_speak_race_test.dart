import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:monova_app/core/voice/voice_speak.dart';

class _Tts extends FlutterTts {
  final spoken = <String>[], languages = <String>[];
  Completer<dynamic>? firstLanguage;
  int checks = 0;
  bool hasVoice = true, fail = false;
  @override
  Future<dynamic> stop() async => 1;
  @override
  Future<dynamic> isLanguageAvailable(String language) async {
    checks++;
    if (checks == 1 && firstLanguage != null) return firstLanguage!.future;
    return hasVoice;
  }

  @override
  Future<dynamic> setLanguage(String language) async {
    languages.add(language);
    return 1;
  }

  @override
  Future<dynamic> speak(String text, {bool focus = false}) async {
    if (fail) throw StateError('test engine');
    spoken.add(text);
    return 1;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Telugu reads romanized names without changing English replies', () async {
    final tts = _Tts();
    final speaker = VoiceSpeaker(tts: tts);
    await speaker.speak('Lingaiah, Mallayya, లింగయ్య', langCode: 'te');
    await speaker.speak('Lingaiah');
    expect(tts.spoken, ['లింగయ్య, మల్లయ్య, లింగయ్య', 'Lingaiah']);
  });
  test('stop prevents a pending speech request from speaking later', () async {
    final tts = _Tts()..firstLanguage = Completer<dynamic>();
    final speaker = VoiceSpeaker(tts: tts);
    final pending = speaker.speak('old answer', langCode: 'te');
    await Future<void>.delayed(Duration.zero);
    await speaker.stop();
    tts.firstLanguage!.complete(true);
    await pending;
    expect(tts.spoken, isEmpty);
  });
  test('a newer reply supersedes an older locale lookup', () async {
    final tts = _Tts()..firstLanguage = Completer<dynamic>();
    final speaker = VoiceSpeaker(tts: tts);
    final old = speaker.speak('old answer', langCode: 'te');
    await Future<void>.delayed(Duration.zero);
    await speaker.speak('new answer');
    tts.firstLanguage!.complete(true);
    await old;
    expect(tts.spoken, ['new answer']);
  });
  test(
    'missing language keeps the answer on screen and an engine failure stays nonfatal',
    () async {
      final tts = _Tts()..hasVoice = false;
      final speaker = VoiceSpeaker(tts: tts);
      await speaker.speak('visible answer', langCode: 'te');
      expect(tts.languages, isEmpty);
      expect(tts.spoken, isEmpty);
      expect(speaker.unavailableLocale, 'te-IN');
      tts.hasVoice = true;
      await speaker.speak('మొత్తం బాకీ', langCode: 'te');
      expect(tts.languages, ['te-IN']);
      expect(tts.spoken, ['మొత్తం బాకీ']);
      tts.fail = true;
      await expectLater(speaker.speak('next answer'), completes);
    },
  );
}
