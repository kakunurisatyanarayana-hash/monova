import '../local_store.dart';
import '../ocr_text.dart';
import 'dining.dart';

const menuKey = 'monova.dining.menu.v1';
String dishKey(String name) =>
    name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// Require an unambiguous final price. Leave headers, multiple price columns
/// and uncertain lines in the review editor for a human decision.
class MenuDraft {
  final items = <String, OrderLine>{};
  final errors = <int>[];
  static final _row = RegExp(
    r'^(.+?)(?:\s+|[.]{2,}|[:=₹-])\s*(?:(?:rs\.?|inr|₹)\s*)?(\d{1,6}|\d{1,3},\d{3})(?:\.(\d{1,2}))?\s*(?:/-?|-|₹|rs\.?)?$',
    caseSensitive: false,
  );
  MenuDraft(String raw) {
    final rows = normalizeOcrText(raw).split('\n');
    for (final (i, row) in rows.indexed) {
      final text = row.trim().replaceFirst(RegExp(r'^\d{1,3}[.)]\s+'), '');
      if (text.isEmpty) continue;
      final match = _row.firstMatch(text);
      final name = (match?[1] ?? '')
          .replaceFirst(RegExp(r'[\s.:=\-]+$'), '')
          .trim()
          .replaceAll(RegExp(r'\s+'), ' ');
      final price = match == null
          ? 0
          : int.parse(match[2]!.replaceAll(',', '')) * 100 +
                int.parse((match[3] ?? '').padRight(2, '0'));
      final key = dishKey(name);
      if (text.contains(RegExp(r"\s-\d")) ||
          price <= 0 ||
          !RegExp(r'\p{L}', unicode: true).hasMatch(name) ||
          RegExp(
            r'(?:^|\s)\d+([.,]\d+)?$|[₹%]|^(?:total|subtotal|gst|phone|mobile|tax|grand total)\b',
            caseSensitive: false,
          ).hasMatch(name) ||
          items.containsKey(key)) {
        errors.add(i + 1);
        continue;
      }
      items[key] = OrderLine(name, price, 1);
    }
  }
  bool get valid => items.isNotEmpty && errors.isEmpty;
}

class FoodMenuStore {
  static Future<List<OrderLine>> load() async => [
    for (final item in (await LocalStore.open()).readList(
      menuKey,
      strict: true,
    ))
      OrderLine.read(item),
  ];
  static Future<void> save(List<OrderLine> list) async {
    if (list.any((l) => l.name.trim().isEmpty || l.price <= 0) ||
        list.map((l) => dishKey(l.name)).toSet().length != list.length) {
      throw ArgumentError('Invalid menu');
    }
    await (await LocalStore.open()).writeList(menuKey, [
      for (final line in list) line.json(),
    ]);
  }
}
