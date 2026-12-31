import 'dart:convert';

/// Long content is split across several QR codes, and the scanner puts them back together.
/// Each part is a short code, so phone cameras read it reliably. Pure Dart, no camera or screen code.

/// Marks a part of a longer message: `MONOVA-PART|<id>|<part>|<total>|<text>`
const partHeader = 'MONOVA-PART|';

/// Content up to this many bytes goes in one code. Longer content is split into parts of [partBytes].
const singleCodeMaxBytes = 250;
const partBytes = 200;

/// Sanity limit for the whole message, so a mistake cannot make hundreds of codes.
const maxMessageBytes = 20000;

/// A short, stable id for one message, so parts of different messages are not mixed up.
String messageId(String payload) {
  // FNV-1a: the same text gives the same id on every run.
  var hash = 0x811c9dc5;
  for (final b in utf8.encode(payload)) {
    hash = ((hash ^ b) * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(36);
}

/// The codes to show for [payload]: one code when it is short, otherwise numbered parts in order.
List<String> splitIntoCodes(String payload) {
  if (utf8.encode(payload).length <= singleCodeMaxBytes) return [payload];
  final id = messageId(payload);
  final chunks = <String>[];
  var buffer = StringBuffer();
  var bytes = 0;
  // Split by characters, never inside one, so every part is valid text.
  for (final rune in payload.runes) {
    final ch = String.fromCharCode(rune);
    final size = utf8.encode(ch).length;
    if (bytes + size > partBytes && bytes > 0) {
      chunks.add(buffer.toString());
      buffer = StringBuffer();
      bytes = 0;
    }
    buffer.write(ch);
    bytes += size;
  }
  if (bytes > 0) chunks.add(buffer.toString());
  final total = chunks.length;
  return [for (var i = 0; i < total; i++) '$partHeader$id|${i + 1}|$total|${chunks[i]}'];
}

/// Collects the parts of one message as they are scanned. Feed every scanned code to [add].
class PartCollector {
  String? _id;
  int _total = 0;
  final Map<int, String> _parts = {};

  /// How many parts have been read so far, and how many there are in all.
  int get read => _parts.length;
  int get total => _total;

  void reset() {
    _id = null;
    _total = 0;
    _parts.clear();
  }

  /// Returns the complete message once every part is read, or null while parts are still missing.
  /// Codes that are not parts are returned unchanged, so the caller can use them directly.
  String? add(String raw) {
    if (!raw.startsWith(partHeader)) return raw;
    final fields = raw.substring(partHeader.length).split('|');
    if (fields.length < 4) return null;
    final id = fields[0];
    final index = int.tryParse(fields[1]);
    final total = int.tryParse(fields[2]);
    if (index == null || total == null || total < 1 || index < 1 || index > total) return null;
    // The text itself can contain '|', so the rest of the line is kept as the part text.
    final body = raw.substring(partHeader.length + id.length + fields[1].length + fields[2].length + 3);
    if (id != _id || total != _total) {
      _id = id;
      _total = total;
      _parts.clear();
    }
    _parts[index] = body;
    if (_parts.length < _total) return null;
    final text = StringBuffer();
    for (var i = 1; i <= _total; i++) {
      text.write(_parts[i] ?? '');
    }
    reset();
    return text.toString();
  }
}
