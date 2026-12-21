import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/features/fees/fee_forms.dart';

void main() {
  test('rupees are converted to paise', () {
    expect(rupeesToPaise('12.5'), 1250);
    expect(rupeesToPaise('1,200'), 120000);
    expect(rupeesToPaise(' 300 '), 30000);
  });

  test('zero, negative and non-numeric amounts are refused', () {
    expect(rupeesToPaise('0'), isNull);
    expect(rupeesToPaise('-5'), isNull);
    expect(rupeesToPaise('abc'), isNull);
    expect(rupeesToPaise(''), isNull);
  });

  test('dates are written as yyyy-mm-dd', () {
    expect(ymd(DateTime(2026, 1, 5)), '2026-01-05');
  });
}
