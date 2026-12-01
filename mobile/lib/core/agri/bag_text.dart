/// Pulls bag weights out of text read from a paper slip (photo or typed).
/// Rules, so nothing is guessed:
///   - a line that looks like a date or time is skipped (for example 12/11/2026 or 10:30);
///   - a leading item number is dropped when the line has exactly one weight after it ("3. 52.5" gives 52.5);
///   - only numbers from 1 to 300 kg are kept, so stray numbers such as years are ignored.
/// The result is shown to the user for review before any bag is filled.
List<double> parseBagWeightText(String text) {
  final out = <double>[];
  final number = RegExp(r'\d+(?:[.,]\d+)?');
  final datePattern = RegExp(r'\d{1,2}\s*[/\-:]\s*\d{1,2}');
  for (final rawLine in text.split(RegExp(r'[\r\n]+'))) {
    final line = rawLine.trim();
    if (line.isEmpty || datePattern.hasMatch(line)) continue;
    final tokens = number.allMatches(line).map((m) => m.group(0)!.replaceAll(',', '.')).toList();
    if (tokens.length == 2 && !tokens[0].contains('.') && int.tryParse(tokens[0]) != null) {
      tokens.removeAt(0);
    }
    for (final t in tokens) {
      final v = double.tryParse(t);
      if (v != null && v >= 1 && v <= 300) out.add(v);
    }
  }
  return out;
}
