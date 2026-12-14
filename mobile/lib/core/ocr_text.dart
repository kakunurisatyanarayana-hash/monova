/// Clean OCR spacing and decimal digits without changing letters in names.
String normalizeOcrText(String text) {
  const zeroes = [
    0x0660,
    0x06f0,
    0x0966,
    0x09e6,
    0x0a66,
    0x0ae6,
    0x0b66,
    0x0be6,
    0x0c66,
    0x0ce6,
    0x0d66,
    0xff10,
  ];
  return String.fromCharCodes(
        text.runes.map((c) {
          for (final zero in zeroes) {
            if (c >= zero && c <= zero + 9) return 48 + c - zero;
          }
          return c;
        }),
      )
      .replaceAll(RegExp('[\u00a0\u2007\u202f]'), ' ')
      .replaceAll(RegExp('[\u200b\u200c\ufeff]'), '')
      .replaceAll(RegExp('[\u2010-\u2015\u2212]'), '-');
}

class OcrLine {
  const OcrLine(
    this.text, {
    required this.left,
    required this.top,
    required this.height,
  });
  final String text;
  final double left, top, height;
  double get centerY => top + height / 2;
}

/// Recognition blocks can arrive out of page order. Read aligned fragments
/// left to right and rows top to bottom, without flattening separate rows.
List<List<OcrLine>> ocrRows(Iterable<OcrLine> input) {
  final lines = input.where((l) => l.text.trim().isNotEmpty).toList()
    ..sort((a, b) => a.centerY.compareTo(b.centerY));
  final rows = <List<OcrLine>>[];
  for (final line in lines) {
    if (rows.isNotEmpty) {
      final anchor = rows.last.first;
      final height = line.height < anchor.height ? line.height : anchor.height;
      if ((line.centerY - anchor.centerY).abs() <= height * .45) {
        rows.last.add(line);
        continue;
      }
    }
    rows.add([line]);
  }
  for (final row in rows) {
    row.sort((a, b) => a.left.compareTo(b.left));
  }
  return rows;
}

String orderedOcrText(Iterable<OcrLine> lines) =>
    ocrRows(lines)
        .map((row) => row.map((l) => l.text.trim()).join(' '))
        .join('\n');

List<String> orderedOcrFragments(Iterable<OcrLine> lines) => [
  for (final row in ocrRows(lines))
    for (final line in row) line.text.trim(),
];
