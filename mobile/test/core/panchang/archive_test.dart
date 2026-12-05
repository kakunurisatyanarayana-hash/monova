import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/panchang/festivals/archive.dart';

void main() {
  group('shipped festival archives', () {
    final years = [2025, 2026, 2027, 2028, 2029, 2030];

    test('every shipped year matches the current festival rules', () {
      for (final y in years) {
        final file = File(FestivalArchive.assetPath(y));
        expect(file.existsSync(), isTrue, reason: '${file.path} is missing. Run: dart run tool/gen_panchang_data.dart');
        final raw = file.readAsStringSync();
        expect(
          raw.contains('"rulesFingerprint": "${FestivalArchive.rulesFingerprint()}"'),
          isTrue,
          reason: '${file.path} was made from older rules. Run: dart run tool/gen_panchang_data.dart',
        );
      }
    });

    test('December 2026 loads from the archive and includes Vaikuntha Ekadashi on 20 December', () {
      final raw = File(FestivalArchive.assetPath(2026)).readAsStringSync();
      final dec = FestivalArchive.monthFromYear(raw, year: 2026, month: 12);
      expect(dec, isNotNull);
      final vaikuntha = [for (final o in dec!) if (o.rule.id == 'vaikuntha_ekadashi') o];
      expect(vaikuntha.length, 1);
      expect(vaikuntha.first.civilDate, DateTime.utc(2026, 12, 20));
    });

    test('an archive for other rules is refused', () {
      final raw = File(FestivalArchive.assetPath(2026)).readAsStringSync().replaceFirst(
            RegExp(r'"rulesFingerprint": "[0-9a-f]+"'),
            '"rulesFingerprint": "0"',
          );
      expect(FestivalArchive.monthFromYear(raw, year: 2026, month: 12), isNull);
    });
  });
}
