import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android can discover native recognition and TTS services', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android.speech.RecognitionService'));
    expect(manifest, contains('android.speech.action.RECOGNIZE_SPEECH'));
    expect(manifest, contains('android.intent.action.TTS_SERVICE'));
    expect(manifest, isNot(contains('android.intent.action.RECOGNIZE_SPEECH')));
  });
  test('release APK and app bundle never compile shared private AI tokens', () {
    final workflow = File('../.github/workflows/offline-apk.yml')
        .readAsStringSync();
    for (final key in ['HUGGINGFACE_TOKEN', 'GEMINI_API_KEY']) {
      expect(
        RegExp('--dart-define(?:=|\\s+)$key=').hasMatch(workflow),
        isFalse,
        reason: key,
      );
    }
  });
  test(
    'local dotenv variants are ignored while safe examples remain addable',
    () {
      for (final name in [
        'mobile/.env',
        'mobile/.env.local',
        'mobile/.env.production',
      ]) {
        expect(
          Process.runSync('git', [
            'check-ignore',
            '-q',
            name,
          ], workingDirectory: '..').exitCode,
          0,
          reason: name,
        );
      }
      expect(
        Process.runSync('git', [
          'check-ignore',
          '-q',
          'mobile/.env.example',
        ], workingDirectory: '..').exitCode,
        1,
      );
    },
  );
}
