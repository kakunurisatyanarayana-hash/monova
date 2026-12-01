import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/bag_text.dart';

void main() {
  test('weights are read one per line, with item numbers dropped', () {
    expect(parseBagWeightText('1. 52.5\n2. 51\n3. 49.8'), [52.5, 51, 49.8]);
  });

  test('weights separated by commas or spaces on one line are all read', () {
    expect(parseBagWeightText('52.5, 51 49.8'), [52.5, 51, 49.8]);
  });

  test('a comma decimal from a slip is read as a decimal point', () {
    expect(parseBagWeightText('52,5'), [52.5]);
  });

  test('dates and times are skipped, and numbers outside 1 to 300 kg are ignored', () {
    expect(parseBagWeightText('12/11/2026\n10:30\n52.5\n2026\n0\n500'), [52.5]);
  });

  test('empty text gives no weights', () {
    expect(parseBagWeightText('   \n'), isEmpty);
  });
}
