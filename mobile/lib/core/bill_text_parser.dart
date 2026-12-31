import 'ocr_text.dart';

/// Fields remain suggestions for review before saving.
class ParsedBill {
  const ParsedBill({
    this.date,
    this.amountRupees,
    this.billerName,
    this.itemsText = '',
  });
  final DateTime? date;
  final double? amountRupees;
  final String? billerName;
  final String itemsText;
  bool get isEmpty =>
      date == null &&
      amountRupees == null &&
      billerName == null &&
      itemsText.isEmpty;
}

const _months = {
  'jan': 1,
  'feb': 2,
  'mar': 3,
  'apr': 4,
  'may': 5,
  'jun': 6,
  'jul': 7,
  'aug': 8,
  'sep': 9,
  'oct': 10,
  'nov': 11,
  'dec': 12,
};
const _amountLabels = [
  'grand total',
  'net amount',
  'net payable',
  'amount payable',
  'final price',
  'total amount',
  'amount due',
  'total',
  'amount',
];
const _nameLabels = [
  'bill to',
  'billed to',
  'sold to',
  'customer name',
  'name of biller',
  'biller',
  'customer',
  'name',
  'm/s',
  'ms',
];
final _metadata = RegExp(
  r'\b(?:invoice|bill\s*(?:no|number)|reference|ref|phone|mobile|tel|gstin|gst|ifsc|account|date|time|qty|quantity|weight|rate|subtotal|sub\s+total|tax|discount|cash|change|paid|balance)\b',
  caseSensitive: false,
);
final _dateToken = RegExp(r'\d{1,4}[./-]\d{1,2}[./-]\d{2,4}');
final _money = RegExp(
  r'(?:rs\.?|inr|₹)?\s*([0-9]{1,3}(?:,[0-9]{2,3})+(?:\.\d{1,2})?|[0-9]+(?:\.\d{1,2})?)',
  caseSensitive: false,
);

ParsedBill parseBillText(String text) {
  final lines = normalizeOcrText(text)
      .split(RegExp(r'[\r\n]+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  return ParsedBill(
    date: _findDate(lines),
    amountRupees: _findAmount(lines),
    billerName: _findName(lines),
    itemsText: _findItems(lines),
  );
}

bool _validDate(int y, int m, int d) =>
    y >= 2000 &&
    y <= 2100 &&
    m >= 1 &&
    m <= 12 &&
    d >= 1 &&
    d <= 31 &&
    DateTime(y, m, d).day == d;
DateTime? _findDate(List<String> lines) {
  final iso = RegExp(r'(?<!\d)(20\d{2})[./-](\d{1,2})[./-](\d{1,2})(?!\d)');
  final numeric = RegExp(r'(?<!\d)(\d{1,2})[./-](\d{1,2})[./-](\d{2,4})(?!\d)');
  final textual = RegExp(
    r'(\d{1,2})\s*[- ]?\s*([A-Za-z]{3,})\s*[- ,]?\s*(\d{2,4})',
  );
  final ordered = [
    ...lines.where(
      (l) => RegExp(
        r'^(?:invoice\s+|bill\s+)?date\b',
        caseSensitive: false,
      ).hasMatch(l),
    ),
    ...lines,
  ];
  for (final line in ordered) {
    if (RegExp(
      r'\b(?:due|expiry|manufactured|delivery)\b',
      caseSensitive: false,
    ).hasMatch(line)) {
      continue;
    }
    final i = iso.firstMatch(line);
    if (i != null) {
      final y = int.parse(i.group(1)!),
          m = int.parse(i.group(2)!),
          d = int.parse(i.group(3)!);
      if (_validDate(y, m, d)) return DateTime(y, m, d);
      continue;
    }
    final n = numeric.firstMatch(line);
    if (n != null) {
      final d = int.parse(n.group(1)!), m = int.parse(n.group(2)!);
      var y = int.parse(n.group(3)!);
      if (y < 100) y += 2000;
      if (_validDate(y, m, d)) return DateTime(y, m, d);
    }
    final t = textual.firstMatch(line);
    if (t != null) {
      final m = _months[t.group(2)!.substring(0, 3).toLowerCase()],
          d = int.parse(t.group(1)!);
      var y = int.parse(t.group(3)!);
      if (y < 100) y += 2000;
      if (m != null && _validDate(y, m, d)) return DateTime(y, m, d);
    }
  }
  return null;
}

double? _numberIn(String text) {
  final values = <double>[];
  for (final m in _money.allMatches(text)) {
    if (text.substring(m.end).trimLeft().startsWith('%')) continue;
    if (m.start > 0 &&
        !RegExp(r'^\s').hasMatch(m.group(0)!) &&
        RegExp(r'[A-Za-z0-9]').hasMatch(text[m.start - 1])) {
      continue;
    }
    if (m.end < text.length && RegExp(r'[A-Za-z0-9]').hasMatch(text[m.end])) {
      continue;
    }
    final v = double.tryParse(m.group(1)!.replaceAll(',', ''));
    if (v != null && v > 0 && v < 10000000) values.add(v);
  }
  return values.isEmpty ? null : values.last;
}

double? _findAmount(List<String> lines) {
  for (final label in _amountLabels) {
    final pattern = RegExp('^${RegExp.escape(label)}\\b', caseSensitive: false);
    final values = <double>{};
    for (var i = 0; i < lines.length; i++) {
      final m = pattern.firstMatch(lines[i]);
      if (m == null) continue;
      final tail = lines[i].substring(m.end);
      if (RegExp(
        r'^\s*(?:qty|quantity|items|bags|weight|tax)\b',
        caseSensitive: false,
      ).hasMatch(tail)) {
        continue;
      }
      var v = _numberIn(tail);
      if (v == null &&
          RegExp(
            r'^\s*[:=\-]?\s*(?:rs\.?|inr|₹)?\s*$',
            caseSensitive: false,
          ).hasMatch(tail) &&
          i + 1 < lines.length) {
        final next = lines[i + 1];
        if (RegExp(
          r'^\s*(?:rs\.?|inr|₹)?\s*[\d, .]+\s*$',
          caseSensitive: false,
        ).hasMatch(next)) {
          v = _numberIn(next);
        }
      }
      if (v != null) values.add(v);
    }
    if (values.isNotEmpty) return values.length == 1 ? values.single : null;
  }
  double? best;
  for (final line in lines) {
    if (_metadata.hasMatch(line) ||
        _dateToken.hasMatch(line) ||
        !RegExp(r'[\p{L}₹]', unicode: true).hasMatch(line)) {
      continue;
    }
    final v = _numberIn(line);
    if (v != null && (best == null || v > best)) best = v;
  }
  return best;
}

String? _findName(List<String> lines) {
  for (final label in _nameLabels) {
    final pattern = RegExp(
      '^${RegExp.escape(label)}\\b\\s*[:.\\-]?\\s*',
      caseSensitive: false,
    );
    for (var i = 0; i < lines.length; i++) {
      final m = pattern.firstMatch(lines[i]);
      if (m == null) continue;
      var rest = lines[i].substring(m.end).trim();
      if (rest.isEmpty && i + 1 < lines.length) rest = lines[i + 1];
      rest = rest.replaceAll(RegExp(r'\s{2,}.*$'), '').trim();
      if (rest.length >= 3 &&
          rest.length <= 80 &&
          RegExp(r"^[\p{L}][\p{L} .'’\-]*$", unicode: true).hasMatch(rest) &&
          !_metadata.hasMatch(rest)) {
        return rest;
      }
    }
  }
  return null;
}

String _findItems(List<String> lines) {
  final items = <String>[];
  for (final line in lines) {
    if (_metadata.hasMatch(line) ||
        RegExp(
          r'\b(?:total|amount|name|customer|thank|address|cgst|sgst)\b|bill to|m/s',
          caseSensitive: false,
        ).hasMatch(line)) {
      continue;
    }
    if (!RegExp(r'\p{L}{3,}', unicode: true).hasMatch(line) ||
        !RegExp(r'\d').hasMatch(line)) {
      continue;
    }
    // Preserve quantity times unit price as a single description. Otherwise
    // removing the trailing price leaves a dangling multiplier ("Tea 2 x").
    final unitPrice = RegExp(
      r'\d\s*[x×]\s*(?:(?:rs\.?|inr|₹)\s*)?\d[\d,.]*\s*$',
      caseSensitive: false,
    ).hasMatch(line);
    final name = unitPrice
        ? line.trim()
        : line
              .split(
                RegExp(
                  r'\s{2,}|\s+(?:rs\.?|inr|₹)|\s+\d[\d,.]*\s*$',
                  caseSensitive: false,
                ),
              )
              .first
              .trim();
    if (name.length >= 3 && !items.contains(name)) items.add(name);
    if (items.length == 5) break;
  }
  return items.join(', ');
}
