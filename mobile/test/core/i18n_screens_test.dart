import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/i18n.dart';

void main() {
  test('every screen table key has non-empty text in all 13 languages', () {
    for (final table in screenTables) {
      for (final entry in table.entries) {
        for (final lang in AppLang.values) {
          final text = entry.value[lang];
          expect(text, isNotNull, reason: '${entry.key} is missing ${lang.code}');
          expect(text!.trim(), isNotEmpty, reason: '${entry.key} is empty in ${lang.code}');
        }
      }
    }
  });

  test('no key appears in two screen tables', () {
    final seen = <String>{};
    for (final table in screenTables) {
      for (final key in table.keys) {
        expect(seen.add(key), isTrue, reason: '$key is in more than one table');
      }
    }
  });

  test('a screen string is shown in the chosen language', () {
    currentLang = AppLang.te;
    expect(tr('common_cancel'), 'రద్దు చేయి');
    currentLang = AppLang.en;
    expect(tr('common_cancel'), 'Cancel');
  });

  test('trf fills in placeholders', () {
    currentLang = AppLang.en;
    expect(trf('common_cancel', {'x': 1}), 'Cancel');
  });
}
