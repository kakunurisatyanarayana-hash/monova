import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/qr_parts.dart';

void main() {
  test('a short message stays in one code', () {
    expect(splitIntoCodes('WIFI:T:WPA;S:Home;P:x;;'), ['WIFI:T:WPA;S:Home;P:x;;']);
  });

  test('a long message is split into codes that rebuild the exact text, in any scanning order', () {
    final text = 'Wedding of Ravi and Meena | 12 Dec 2026 | Hall 3, मुहूर्त 10:00 | ' * 40;
    final codes = splitIntoCodes(text);
    expect(codes.length, greaterThan(1));
    for (final code in codes) {
      expect(code.length, lessThan(400));
    }

    final collector = PartCollector();
    String? result;
    for (final code in codes.reversed) {
      result = collector.add(code);
    }
    expect(result, text);
  });

  test('missing parts are reported and nothing is returned until all are read', () {
    final codes = splitIntoCodes('a' * 900);
    final collector = PartCollector();
    expect(collector.add(codes[0]), isNull);
    expect(collector.read, 1);
    expect(collector.total, codes.length);
    expect(collector.add(codes[1]), isNull);
  });

  test('an ordinary code passes straight through the collector', () {
    expect(PartCollector().add('geo:17.385,78.4867'), 'geo:17.385,78.4867');
  });
}
