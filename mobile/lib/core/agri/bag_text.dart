import '../ocr_text.dart';

/// Weights are suggestions for review; identifiers and totals are excluded.
List<double> parseBagWeightText(String text) {
  final out = <double>[];
  final number = RegExp(r'\d+(?:[.,]\d+)?');
  final date = RegExp(r'\d{1,2}\s*[/\-:]\s*\d{1,2}');
  for (final raw in normalizeOcrText(text).split(RegExp(r'[\r\n]+'))) {
    final line = raw.trim();
    if (line.isEmpty ||
        date.hasMatch(line) ||
        RegExp(
          r'\b(?:invoice|bill|phone|mobile|gst|total|gross|rate|qty|quantity|date|time)\b',
          caseSensitive: false,
        ).hasMatch(line)) {
      continue;
    }
    final tokens = number
        .allMatches(line)
        .map((m) => m.group(0)!.replaceAll(',', '.'))
        .toList();
    if (tokens.length == 2 && RegExp(r'^\s*\d+\s*[.)]\s+').hasMatch(line)) {
      tokens.removeAt(0);
    }
    for (final t in tokens) {
      final v = double.tryParse(t);
      if (v != null && v >= 1 && v <= 300) out.add(v);
    }
  }
  return out;
}
