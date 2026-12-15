import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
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
