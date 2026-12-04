import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/voice/model_download.dart';
import 'package:monova_app/core/voice/name_sound.dart';
import 'package:monova_app/core/voice/voice_actions.dart';

void main() {
  group('Telugu script in Latin letters', () {
    test('కల్పన reads as kalpana', () {
      expect(romanizeTelugu('కల్పన'), 'kalpana');
    });

    test('a Telugu name and its English spelling share one sound key', () {
      expect(nameSoundKey('కల్పన'), nameSoundKey('Kalpana'));
      expect(nameSoundKey('Kalpana'), nameSoundKey('Kalpna'));
    });

    test('different names do not share a key', () {
      expect(nameSoundKey('Kalpana'), isNot(nameSoundKey('Ravi')));
    });
  });

  group('matching a spoken name to saved names', () {
    test('a Telugu-script name finds the saved English name', () {
      expect(matchNameIndexes(['Ravi', 'Kalpana'], 'కల్పన'), [1]);
    });

    test('an exact or partial match still wins before sounds are tried', () {
      expect(matchNameIndexes(['Satyanarayana', 'Ravi'], 'Ravi'), [1]);
    });

    test('no match returns nothing', () {
      expect(matchNameIndexes(['Ravi'], 'కల్పన'), isEmpty);
    });
  });

  group('model download helpers', () {
    test('a partial file is continued with a Range header', () {
      expect(rangeHeaderFor(1024), 'bytes=1024-');
    });

    test('no partial file starts from zero, with no Range header', () {
      expect(rangeHeaderFor(0), isNull);
    });

    test('only a 206 reply keeps the partial file', () {
      expect(keepsPartialFor(HttpStatus.partialContent), isTrue);
      expect(keepsPartialFor(HttpStatus.ok), isFalse);
    });

    test('percent is zero until the total is known, then counts up', () {
      expect(const ModelDownloadProgress(500, 0).percent, 0);
      expect(const ModelDownloadProgress(250, 1000).percent, 25);
      expect(const ModelDownloadProgress(1200, 1000).percent, 100);
    });
  });
}
