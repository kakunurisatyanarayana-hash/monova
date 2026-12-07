import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/i18n_indic.dart';

void main() {
  test('every key shows text in all 13 languages (main, Indic and screen tables combined)', () {
    final keys = <String>{...mainStrings.keys, ...indicStrings.keys};
    for (final t in screenTables) {
      keys.addAll(t.keys);
    }
    final problems = <String>[];
    for (final key in keys) {
      final missing = <String>[];
      for (final l in AppLang.values) {
        final text = mainStrings[key]?[l] ?? indicStrings[key]?[l] ?? _screenText(key, l);
        if (text == null || text.trim().isEmpty) missing.add(l.code);
      }
      if (missing.isNotEmpty) problems.add('$key missing ${missing.join(',')}');
    }
    problems.sort();
    expect(problems, isEmpty, reason: '${problems.length} keys with missing languages:\n${problems.join('\n')}');
  });
}

String? _screenText(String key, AppLang l) {
  for (final t in screenTables) {
    final text = t[key]?[l];
    if (text != null) return text;
  }
  return null;
}
