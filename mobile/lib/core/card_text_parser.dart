import 'card_rules.dart';
import 'ocr_text.dart';

class ParsedCard {
  const ParsedCard({
    this.digits,
    this.expiryMonth,
    this.expiryYear,
    this.holder,
    this.bank,
  });
  final String? digits;
  final int? expiryMonth, expiryYear;
  final String? holder, bank;
  bool get isEmpty =>
      digits == null && expiryMonth == null && holder == null && bank == null;
}

final _letters = RegExp(r'\p{L}', unicode: true);
final _noiseNumber = RegExp(
  r'^\s*(?:phone|mobile|tel\b|helpline|toll|customer\s+(?:care|service)|account\b|a/c|ifsc|gst|invoice|reference|cvv|cvc|security\s+code|valid\s+from|valid\s+thru|exp(?:iry|ires)?\b|issued?\b)',
  caseSensitive: false,
);
final _numberSpan = RegExp(r'[0-9OoIl|SB]+(?:[ \t-]+[0-9OoIl|SB]+)*');
const _repairs = {
  'O': '0',
  'o': '0',
  'I': '1',
  'l': '1',
  '|': '1',
  'S': '5',
  'B': '8',
};

String? _numeric(String input) {
  final compact = input.replaceAll(RegExp(r'[\s-]'), '');
  if (compact.isEmpty || !RegExp(r'^[0-9OoIl|SB]+$').hasMatch(compact)) {
    return null;
  }
  if (RegExp(r'\d').allMatches(compact).length < (compact.length * .5).ceil()) {
    return null;
  }
  return compact.split('').map((c) => _repairs[c] ?? c).join();
}

bool _validPan(String value) {
  // A 12-digit fragment is not a complete scanned payment-card number.
  if (value.length < 13 || !isValidCardNumber(value)) return false;
  return switch (detectNetwork(value)) {
    'Visa' => [13, 16, 19].contains(value.length),
    'Mastercard' => value.length == 16,
    'Amex' => value.length == 15,
    'RuPay' => [16, 19].contains(value.length),
    _ => value.length >= 14,
  };
}

ParsedCard parseCardText(String text, {Iterable<String>? sourceLines}) {
  final lines = normalizeOcrText(text)
      .split(RegExp(r'[\r\n]+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  final fragments = sourceLines == null
      ? lines
      : sourceLines.map(normalizeOcrText).toList();
  final digits = _findNumber(lines);
  final expiry = _findExpiry(lines);
  return ParsedCard(
    digits: digits,
    expiryMonth: expiry?.$1,
    expiryYear: expiry?.$2,
    holder: _findHolder(fragments, allowSingle: digits != null),
    bank: _findBank(fragments),
  );
}

String? _findNumber(List<String> lines) {
  final found = <String>{};
  void add(String? value) {
    if (value != null && _validPan(value)) found.add(value);
  }

  void groups(List<String> parts) {
    add(_numeric(parts.join()));
    // Only whole printed groups, never arbitrary 12-19 digit windows.
    for (var start = 0; start + 4 <= parts.length; start++) {
      final four = parts.sublist(start, start + 4);
      if (four.every((p) => p.length == 4)) add(_numeric(four.join()));
    }
  }

  var vertical = <String>[];
  void flush() {
    if (vertical.length > 1) groups(vertical);
    vertical = [];
  }

  for (final line in lines) {
    if (_noiseNumber.hasMatch(line)) {
      flush();
      continue;
    }
    for (final m in _numberSpan.allMatches(line)) {
      if (m.start > 0 && _letters.hasMatch(line[m.start - 1])) continue;
      if (m.end < line.length && _letters.hasMatch(line[m.end])) continue;
      groups(m.group(0)!.split(RegExp(r'[ \t-]+')));
    }
    final body = line.replaceFirst(
      RegExp(
        r'^(?:card\s*(?:number|no\.?|#)|pan)\s*[:#-]?\s*',
        caseSensitive: false,
      ),
      '',
    );
    final part = _numeric(body);
    if (part != null &&
        part.length >= 3 &&
        part.length <= 12 &&
        part.length != 10) {
      if (vertical.fold<int>(0, (n, p) => n + p.length) + part.length > 24) {
        flush();
      }
      vertical.add(part);
    } else {
      flush();
    }
  }
  flush();
  // Two complete PANs in one photo need a human choice, not a random winner.
  return found.length == 1 ? found.single : null;
}

(int, int)? _findExpiry(List<String> lines) {
  final labelled = <(int, int)>{}, fallback = <(int, int)>{};
  final pattern = RegExp(
    r'(?<!\d)(0?[1-9]|1[0-2])\s*[/\-]\s*(20\d{2}|\d{2})(?!\d)',
  );
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final label = RegExp(
      r'valid\s*(?:thru|through|until)|exp(?:iry|ires)?\b',
      caseSensitive: false,
    ).firstMatch(line);
    final matches = pattern
        .allMatches(label == null ? line : line.substring(label.end))
        .toList();
    if (label != null && matches.isEmpty && i + 1 < lines.length) {
      matches.addAll(pattern.allMatches(lines[i + 1]));
    }
    if (label == null &&
        RegExp(r'valid\s*from|issued?', caseSensitive: false).hasMatch(line)) {
      continue;
    }
    for (final m in matches) {
      final year = int.parse(m.group(2)!);
      (label == null ? fallback : labelled).add((
        int.parse(m.group(1)!),
        year < 100 ? year + 2000 : year,
      ));
    }
  }
  final values = labelled.isNotEmpty ? labelled : fallback;
  return values.length == 1 ? values.single : null;
}

const _notNames = {
  'BANK',
  'VISA',
  'MASTER',
  'MASTERCARD',
  'RUPAY',
  'AMEX',
  'AMERICAN',
  'EXPRESS',
  'DEBIT',
  'CREDIT',
  'PLATINUM',
  'GOLD',
  'SIGNATURE',
  'VALID',
  'THRU',
  'FROM',
  'MONTH',
  'YEAR',
  'CARD',
  'MEMBER',
  'AUTHORISED',
  'AUTHORIZED',
  'CONTACTLESS',
  'INTERNATIONAL',
  'WORLD',
  'CLASSIC',
  'ELECTRONIC',
  'USE',
  'ONLY',
  'NETWORK',
  'CUSTOMER',
  'CARDHOLDER',
  'SAVINGS',
  'NAME',
  'ON',
  'SERVICE',
  'PLEASE',
  'SHARE',
  'PIN',
  'CVV',
  'SECURITY',
  'PROPERTY',
  'TOLL',
  'FREE',
  'HDFC',
  'ICICI',
  'SBI',
  'AXIS',
  'KOTAK',
  'IDFC',
  'IDBI',
  'TITANIUM',
  'BUSINESS',
  'PRIVILEGE',
  'REWARDS',
  'GLOBAL',
  'CORPORATE',
  'INFINITE',
  'PREMIUM',
  'INDIA',
  'STATE',
  'BENEFITS',
};
final _holderLabel = RegExp(
  r'\b(?:name\s+on\s+(?:the\s+)?card|card\s*holder(?:\s*(?:name|since))?|holder\s*name|name)\s*[:.-]?\s*',
  caseSensitive: false,
);

String? _name(
  String input, {
  required bool explicit,
  bool allowSingle = false,
}) {
  final value = input.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (!RegExp(r"^[\p{L}][\p{L} .'’\-]{2,65}$", unicode: true).hasMatch(value)) {
    return null;
  }
  final words = value.split(' ');
  if (words.length > 6 || (!explicit && !allowSingle && words.length < 2)) {
    return null;
  }
  if (words.any(
    (w) =>
        _notNames.contains(w.replaceAll(RegExp(r"[.'’\-]"), '').toUpperCase()),
  )) {
    return null;
  }
  if (!explicit &&
      words.any(
        (w) =>
            w[0] != w[0].toUpperCase() &&
            !{'de', 'da', 'van', 'von', 'al', 'bin'}.contains(w),
      )) {
    return null;
  }
  return value;
}

String? _findHolder(List<String> lines, {required bool allowSingle}) {
  for (var i = 0; i < lines.length; i++) {
    final label = _holderLabel.firstMatch(lines[i]);
    if (label == null ||
        RegExp(
          r'cardholder\s+since',
          caseSensitive: false,
        ).hasMatch(label.group(0)!)) {
      continue;
    }
    final rest = lines[i].substring(label.end).trim();
    final value = _name(rest, explicit: true);
    if (value != null) return value;
    if (rest.isEmpty && i + 1 < lines.length) {
      final next = _name(lines[i + 1], explicit: true);
      if (next != null) {
        if (!next.contains(' ') && i + 2 < lines.length) {
          final last = _name(lines[i + 2], explicit: true);
          if (last != null && !last.contains(' ')) return '$next $last';
        }
        return next;
      }
    }
  }
  final names = <String>{};
  for (var i = 0; i < lines.length; i++) {
    final value = _name(lines[i], explicit: false, allowSingle: allowSingle);
    if (value == null) continue;
    if (!value.contains(' ') && i + 1 < lines.length) {
      final next = _name(lines[i + 1], explicit: false, allowSingle: true);
      if (next != null && !next.contains(' ')) {
        names.add('$value $next');
        i++;
        continue;
      }
    }
    names.add(value);
  }
  return names.length == 1 ? names.single : null;
}

String? _findBank(List<String> lines) {
  for (final line in lines) {
    if (_holderLabel.hasMatch(line) || RegExp(r'\d').hasMatch(line)) continue;
    if (RegExp(r'\bbank\b', caseSensitive: false).hasMatch(line)) {
      final value = line
          .replaceAll(
            RegExp(
              r'\b(?:VISA|MASTERCARD|RUPAY|DEBIT|CREDIT|CARD)\b',
              caseSensitive: false,
            ),
            '',
          )
          .trim();
      return value.length > 60 ? value.substring(0, 60) : value;
    }
    if (RegExp(
      r'^(?:SBI|HDFC|ICICI|AXIS|IDFC|IDBI|KOTAK)$',
      caseSensitive: false,
    ).hasMatch(line.trim())) {
      return line.trim();
    }
  }
  return null;
}
