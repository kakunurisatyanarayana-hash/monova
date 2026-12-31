import 'dart:convert';

import 'local_store.dart';

const productCodesKey = 'monova.productCodes';

/// A code is an identifier, never a price. Preserve leading zeroes.
class ProductCode {
  const ProductCode(this.id, [this.name]);
  final String? id;
  final String? name;

  static ProductCode? parse(String raw) {
    final text = raw.trim();
    if (text.isEmpty || text.length > 1024) return null;
    if (text.startsWith('{')) {
      try {
        final value = jsonDecode(text);
        if (value is! Map) return null;
        final code = value['barcode'] ?? value['gtin'] ?? value['sku'];
        final label =
            value['productName'] ??
            value['product_name'] ??
            value['itemName'] ??
            value['product'] ??
            (code == null ? null : value['name']);
        final id = code is String || code is int ? _id('$code') : null;
        final name = label is String && validName(label) ? label.trim() : null;
        return id == null && name == null ? null : ProductCode(id, name);
      } on FormatException {
        return null;
      }
    }
    // GS1 Digital Link. Extract the GTIN locally, never open a scanned URL.
    final uri = Uri.tryParse(text);
    if (uri != null && uri.scheme == 'https' && uri.host == 'id.gs1.org') {
      final match = RegExp(r'^/01/([0-9]{14})(?:/|$)').firstMatch(uri.path);
      return match == null ? null : ProductCode(match[1]);
    }
    final id = _id(text);
    return id == null ? null : ProductCode(id);
  }

  static String? _id(String text) =>
      RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._-]{0,63}$').hasMatch(text) ? text : null;

  static bool validName(String s) =>
      s.trim().isNotEmpty &&
      s.length <= 120 &&
      !RegExp(r'[\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]|://').hasMatch(s);

  Future<String?> lookup() async {
    if (id == null) return name;
    final store = await LocalStore.open();
    for (final row in store.readList(productCodesKey, strict: true)) {
      if (row['id'] == id && row['name'] is String) {
        return row['name'] as String;
      }
    }
    return name;
  }

  Future<void> remember(String label) async {
    if (id == null) return;
    if (!validName(label)) throw const FormatException();
    final store = await LocalStore.open();
    final rows = store.readList(productCodesKey, strict: true);
    if (rows.any((r) => r['id'] == id && r['name'] == label.trim())) return;
    rows.removeWhere((r) => r['id'] == id);
    rows.add({'id': id, 'name': label.trim()});
    await store.writeList(productCodesKey, rows);
  }
}
