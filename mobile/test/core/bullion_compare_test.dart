import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/market/bullion_feed.dart';

StoredPrice _price(String product, DateTime day, double value) => StoredPrice(
      productId: product,
      date: day,
      value: value,
      status: 'final',
      sourceId: 'ibja',
      sourceName: 'IBJA',
      licence: '',
      retrievedAt: DateTime.utc(2026, 12, 6),
    );

void main() {
  final reference = DateTime(2026, 12, 4);

  test('months back keep the day of month, and clamp to the end of a shorter month', () {
    expect(monthsBefore(DateTime(2026, 3, 31), 1), DateTime(2026, 2, 28));
    expect(monthsBefore(DateTime(2026, 12, 4), 12), DateTime(2025, 12, 4));
    expect(monthsBefore(DateTime(2026, 12, 4), 3), DateTime(2026, 9, 4));
  });

  test('comparisons use stored values and show null where a day is missing', () {
    final prices = [
      _price('gold_24k', DateTime(2026, 12, 4), 12000),
      _price('gold_24k', DateTime(2026, 12, 3), 11900),
      _price('gold_24k', DateTime(2026, 11, 4), 11000),
    ];
    final rows = dayComparisons(prices, 'gold_24k', 'gram', reference);
    expect(rows.firstWhere((r) => r.label == 'Previous day').value, 11900);
    expect(rows.firstWhere((r) => r.label == 'A week earlier').value, isNull);
    expect(rows.firstWhere((r) => r.label == 'A month earlier').value, 11000);
    expect(rows.firstWhere((r) => r.label == 'A year earlier').value, isNull);
  });

  test('silver is converted to per gram before comparing', () {
    final prices = [_price('silver', DateTime(2026, 12, 3), 250000)];
    expect(valueOnDay(prices, 'silver', DateTime(2026, 12, 3), 'kilogram'), 250);
  });

  test('percent change is null when a side is missing or the base is zero', () {
    expect(percentChange(100, 110), closeTo(10, 1e-9));
    expect(percentChange(null, 110), isNull);
    expect(percentChange(0, 110), isNull);
  });
}
