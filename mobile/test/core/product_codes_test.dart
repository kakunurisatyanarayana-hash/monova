import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/product_codes.dart';
import 'package:monova_app/core/record_backup.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('barcode learns a name once, supports corrections and backup', () async {
    final code = ProductCode.parse('0012345678905')!;
    expect(await code.lookup(), isNull);
    await code.remember('Tea');
    expect(await ProductCode.parse('0012345678905')!.lookup(), 'Tea');
    await code.remember('Green tea');
    final backup = await readRecords();
    expect(backup[productCodesKey], [
      {'id': '0012345678905', 'name': 'Green tea'},
    ]);
    SharedPreferences.setMockInitialValues({});
    await writeRecords(backup);
    expect(await code.lookup(), 'Green tea');
  });
  test('product QR suggests a name and saved corrections win', () async {
    final qr = ProductCode.parse(
      '{"barcode":"00001","name":"Milk","price":99}',
    )!;
    expect(await qr.lookup(), 'Milk');
    await qr.remember('Milk 500 ml');
    expect(await qr.lookup(), 'Milk 500 ml');
    expect(
      await ProductCode.parse('{"productName":"Bread"}')!.lookup(),
      'Bread',
    );
    expect(
      ProductCode.parse('https://id.gs1.org/01/00012345678905')!.id,
      '00012345678905',
    );
  });
  test('reject payment codes, unrelated QR and broken data', () {
    for (final code in [
      'upi://pay?pa=example',
      'https://example.test',
      '{"name":"Person"}',
      '{notJson',
      'WIFI:T:test;',
      'x' * 1100,
    ]) {
      expect(ProductCode.parse(code), isNull);
    }
  });
}
