import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/unit_calc.dart';

UnitDef _u(String category, String symbol) => unitCategories.firstWhere((c) => c.name == category).unit(symbol);

void main() {
  group('land units', () {
    test('1 acre is 43,560 square feet', () {
      expect(convertUnit(1, _u('Area and land', 'acre'), _u('Area and land', 'ft²')), closeTo(43560, 0.001));
    });

    test('1 acre is 100 cents', () {
      expect(convertUnit(1, _u('Area and land', 'acre'), _u('Area and land', 'cent')), closeTo(100, 0.0001));
    });

    test('1 acre is 40 gunta (1 gunta = 1,089 sq ft)', () {
      expect(convertUnit(1, _u('Area and land', 'acre'), _u('Area and land', 'gunta')), closeTo(40, 0.0001));
    });

    test('1 cent is 435.6 square feet and about 40.47 square metres', () {
      expect(convertUnit(1, _u('Area and land', 'cent'), _u('Area and land', 'ft²')), closeTo(435.6, 0.001));
      expect(convertUnit(1, _u('Area and land', 'cent'), _u('Area and land', 'm²')), closeTo(40.4686, 0.001));
    });

    test('1 hectare is 2.471 acres', () {
      expect(convertUnit(1, _u('Area and land', 'ha'), _u('Area and land', 'acre')), closeTo(2.47105, 0.0001));
    });

    test('a chain is 22 yards and a link is 1/100 of a chain', () {
      expect(convertUnit(1, _u('Length', 'ch'), _u('Length', 'yd')), closeTo(22, 0.0001));
      expect(convertUnit(1, _u('Length', 'lk'), _u('Length', 'ch')), closeTo(0.01, 0.00001));
    });

    test('a square chain is 1/10 of an acre', () {
      expect(convertUnit(1, _u('Area and land', 'sq ch'), _u('Area and land', 'acre')), closeTo(0.1, 0.0001));
    });
  });

  group('everyday units', () {
    test('1 metre is 100 centimetres and 1000 millimetres', () {
      expect(convertUnit(1, _u('Length', 'm'), _u('Length', 'cm')), closeTo(100, 0.0001));
      expect(convertUnit(1, _u('Length', 'm'), _u('Length', 'mm')), closeTo(1000, 0.0001));
    });

    test('1 mile is 1,609.344 metres and 1 foot is 12 inches', () {
      expect(convertUnit(1, _u('Length', 'mi'), _u('Length', 'm')), closeTo(1609.344, 0.001));
      expect(convertUnit(12, _u('Length', 'in'), _u('Length', 'ft')), closeTo(1, 0.0001));
    });

    test('1 kilogram is 1000 grams and 1 quintal is 100 kilograms', () {
      expect(convertUnit(1, _u('Weight', 'kg'), _u('Weight', 'g')), closeTo(1000, 0.0001));
      expect(convertUnit(1, _u('Weight', 'quintal'), _u('Weight', 'kg')), closeTo(100, 0.0001));
    });

    test('1 litre is 1,000 millilitres and a US gallon is about 3.785 litres', () {
      expect(convertUnit(1, _u('Volume', 'L'), _u('Volume', 'ml')), closeTo(1000, 0.0001));
      expect(convertUnit(1, _u('Volume', 'gal'), _u('Volume', 'L')), closeTo(3.785, 0.001));
    });

    test('100 km/h is about 62.1 mph', () {
      expect(convertUnit(100, _u('Speed', 'km/h'), _u('Speed', 'mph')), closeTo(62.137, 0.01));
    });
  });

  group('temperature', () {
    test('0 °C is 32 °F and 273.15 K', () {
      expect(convertUnit(0, _u('Temperature', '°C'), _u('Temperature', '°F')), closeTo(32, 0.0001));
      expect(convertUnit(0, _u('Temperature', '°C'), _u('Temperature', 'K')), closeTo(273.15, 0.0001));
    });

    test('100 °F is about 37.78 °C', () {
      expect(convertUnit(100, _u('Temperature', '°F'), _u('Temperature', '°C')), closeTo(37.778, 0.001));
    });
  });

  test('every category has a base unit that converts to itself unchanged', () {
    for (final cat in unitCategories) {
      final u = cat.units.first;
      expect(convertUnit(7, u, u), closeTo(7, 0.000001), reason: cat.name);
    }
  });
}
