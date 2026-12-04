// Unit conversion for the unit converter. Pure Dart, no network.
// Each unit converts to and from a base unit of its category. Temperature is the only category that is not a plain factor.

class UnitDef {
  UnitDef(this.name, this.symbol, this.toBase, this.fromBase);

  /// A unit that is a fixed multiple of the base unit.
  factory UnitDef.linear(String name, String symbol, double factor) => UnitDef(
        name,
        symbol,
        (v) => v * factor,
        (v) => v / factor,
      );

  final String name;
  final String symbol;
  final double Function(double) toBase;
  final double Function(double) fromBase;
}

class UnitCategory {
  const UnitCategory(this.name, this.units, this.note);

  final String name;
  final List<UnitDef> units;

  /// A short line under the category name, about what the base unit is.
  final String note;

  UnitDef unit(String symbol) => units.firstWhere((u) => u.symbol == symbol, orElse: () => units.first);
}

// Land is worked in square metres. Indian land units use the square foot as their base, so they are set from it.
const _sqFt = 0.09290304;
const _sqYd = 0.83612736;

final unitCategories = <UnitCategory>[
  UnitCategory('Length', [
    UnitDef.linear('Millimetre', 'mm', 0.001),
    UnitDef.linear('Centimetre', 'cm', 0.01),
    UnitDef.linear('Metre', 'm', 1),
    UnitDef.linear('Kilometre', 'km', 1000),
    UnitDef.linear('Inch', 'in', 0.0254),
    UnitDef.linear('Foot', 'ft', 0.3048),
    UnitDef.linear('Yard', 'yd', 0.9144),
    UnitDef.linear('Mile', 'mi', 1609.344),
    UnitDef.linear('Nautical mile', 'nmi', 1852),
    UnitDef.linear('Chain', 'ch', 20.1168),
    UnitDef.linear('Link', 'lk', 0.201168),
    UnitDef.linear('Rod', 'rd', 5.0292),
    UnitDef.linear('Furlong', 'fur', 201.168),
  ], 'Base: metre'),
  UnitCategory('Area and land', [
    UnitDef.linear('Square millimetre', 'mm²', 0.000001),
    UnitDef.linear('Square centimetre', 'cm²', 0.0001),
    UnitDef.linear('Square metre', 'm²', 1),
    UnitDef.linear('Square kilometre', 'km²', 1000000),
    UnitDef.linear('Square inch', 'in²', 0.00064516),
    UnitDef.linear('Square foot', 'ft²', _sqFt),
    UnitDef.linear('Square yard', 'yd²', _sqYd),
    UnitDef.linear('Cent', 'cent', 435.6 * _sqFt),
    UnitDef.linear('Gunta', 'gunta', 1089 * _sqFt),
    UnitDef.linear('Ground', 'ground', 2400 * _sqFt),
    UnitDef.linear('Acre', 'acre', 43560 * _sqFt),
    UnitDef.linear('Hectare', 'ha', 10000),
    UnitDef.linear('Are', 'are', 100),
    UnitDef.linear('Square chain', 'sq ch', 404.6856),
  ], 'Base: square metre. Cent, gunta, ground and acre use the Indian and standard land sizes.'),
  UnitCategory('Weight', [
    UnitDef.linear('Milligram', 'mg', 0.000001),
    UnitDef.linear('Gram', 'g', 0.001),
    UnitDef.linear('Kilogram', 'kg', 1),
    UnitDef.linear('Quintal', 'quintal', 100),
    UnitDef.linear('Tonne', 't', 1000),
    UnitDef.linear('Ounce', 'oz', 0.0283495231),
    UnitDef.linear('Pound', 'lb', 0.45359237),
    UnitDef.linear('Tola', 'tola', 0.0116638),
    UnitDef.linear('Maund', 'maund', 37.3242),
  ], 'Base: kilogram. Quintal and maund are common for crops and goods.'),
  UnitCategory('Volume', [
    UnitDef.linear('Millilitre', 'ml', 0.001),
    UnitDef.linear('Litre', 'L', 1),
    UnitDef.linear('Cubic metre', 'm³', 1000),
    UnitDef.linear('US fluid ounce', 'fl oz', 0.0295735296),
    UnitDef.linear('US cup', 'cup', 0.236588),
    UnitDef.linear('US pint', 'pt', 0.473176),
    UnitDef.linear('US gallon', 'gal', 3.78541178),
    UnitDef.linear('UK gallon', 'UK gal', 4.54609),
  ], 'Base: litre'),
  UnitCategory('Speed', [
    UnitDef.linear('Metre per second', 'm/s', 1),
    UnitDef.linear('Kilometre per hour', 'km/h', 1 / 3.6),
    UnitDef.linear('Mile per hour', 'mph', 0.44704),
    UnitDef.linear('Knot', 'kn', 0.514444),
  ], 'Base: metre per second'),
  UnitCategory('Temperature', [
    UnitDef('Celsius', '°C', (v) => v, (v) => v),
    UnitDef('Fahrenheit', '°F', (v) => (v - 32) * 5 / 9, (v) => v * 9 / 5 + 32),
    UnitDef('Kelvin', 'K', (v) => v - 273.15, (v) => v + 273.15),
  ], 'Base: Celsius'),
];

/// Converts [value] from [from] to [to], both units of the same category.
double convertUnit(double value, UnitDef from, UnitDef to) => to.fromBase(from.toBase(value));
