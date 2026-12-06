// Unit conversion for the unit converter. Pure Dart, no network.
// Each unit converts to and from a base unit of its category. Temperature is the only category that is not a plain factor.

import 'i18n.dart';

class UnitDef {
  UnitDef(this.nameKey, this.symbol, this.toBase, this.fromBase);

  /// A unit that is a fixed multiple of the base unit.
  factory UnitDef.linear(String nameKey, String symbol, double factor) => UnitDef(
        nameKey,
        symbol,
        (v) => v * factor,
        (v) => v / factor,
      );

  /// Translation key of the display name. [name] reads it in the current language.
  final String nameKey;
  final String symbol;
  final double Function(double) toBase;
  final double Function(double) fromBase;

  String get name => tr(nameKey);
}

class UnitCategory {
  const UnitCategory(this.nameKey, this.units, this.noteKey);

  /// Translation keys; [name] and [note] are read in the current language when used.
  final String nameKey;
  final List<UnitDef> units;

  /// A short line under the category name, about what the base unit is. Translation key.
  final String noteKey;

  String get name => tr(nameKey);
  String get note => tr(noteKey);

  UnitDef unit(String symbol) => units.firstWhere((u) => u.symbol == symbol, orElse: () => units.first);
}

// Land is worked in square metres. Indian land units use the square foot as their base, so they are set from it.
const _sqFt = 0.09290304;
const _sqYd = 0.83612736;

final unitCategories = <UnitCategory>[
  UnitCategory('cfin_unit_cat_length', [
    UnitDef.linear('cfin_unit_millimetre', 'mm', 0.001),
    UnitDef.linear('cfin_unit_centimetre', 'cm', 0.01),
    UnitDef.linear('cfin_unit_metre', 'm', 1),
    UnitDef.linear('cfin_unit_kilometre', 'km', 1000),
    UnitDef.linear('cfin_unit_inch', 'in', 0.0254),
    UnitDef.linear('cfin_unit_foot', 'ft', 0.3048),
    UnitDef.linear('cfin_unit_yard', 'yd', 0.9144),
    UnitDef.linear('cfin_unit_mile', 'mi', 1609.344),
    UnitDef.linear('cfin_unit_nautical_mile', 'nmi', 1852),
    UnitDef.linear('cfin_unit_chain', 'ch', 20.1168),
    UnitDef.linear('cfin_unit_link', 'lk', 0.201168),
    UnitDef.linear('cfin_unit_rod', 'rd', 5.0292),
    UnitDef.linear('cfin_unit_furlong', 'fur', 201.168),
  ], 'cfin_unit_note_metre'),
  UnitCategory('cfin_unit_cat_area', [
    UnitDef.linear('cfin_unit_square_millimetre', 'mm²', 0.000001),
    UnitDef.linear('cfin_unit_square_centimetre', 'cm²', 0.0001),
    UnitDef.linear('cfin_unit_square_metre', 'm²', 1),
    UnitDef.linear('cfin_unit_square_kilometre', 'km²', 1000000),
    UnitDef.linear('cfin_unit_square_inch', 'in²', 0.00064516),
    UnitDef.linear('cfin_unit_square_foot', 'ft²', _sqFt),
    UnitDef.linear('cfin_unit_square_yard', 'yd²', _sqYd),
    UnitDef.linear('cfin_unit_cent', 'cent', 435.6 * _sqFt),
    UnitDef.linear('cfin_unit_gunta', 'gunta', 1089 * _sqFt),
    UnitDef.linear('cfin_unit_ground', 'ground', 2400 * _sqFt),
    UnitDef.linear('cfin_unit_acre', 'acre', 43560 * _sqFt),
    UnitDef.linear('cfin_unit_hectare', 'ha', 10000),
    UnitDef.linear('cfin_unit_are', 'are', 100),
    UnitDef.linear('cfin_unit_square_chain', 'sq ch', 404.6856),
  ], 'cfin_unit_note_square_metre'),
  UnitCategory('cfin_unit_cat_weight', [
    UnitDef.linear('cfin_unit_milligram', 'mg', 0.000001),
    UnitDef.linear('cfin_unit_gram', 'g', 0.001),
    UnitDef.linear('cfin_unit_kilogram', 'kg', 1),
    UnitDef.linear('cfin_unit_quintal', 'quintal', 100),
    UnitDef.linear('cfin_unit_tonne', 't', 1000),
    UnitDef.linear('cfin_unit_ounce', 'oz', 0.0283495231),
    UnitDef.linear('cfin_unit_pound', 'lb', 0.45359237),
    UnitDef.linear('cfin_unit_tola', 'tola', 0.0116638),
    UnitDef.linear('cfin_unit_maund', 'maund', 37.3242),
  ], 'cfin_unit_note_kilogram'),
  UnitCategory('cfin_unit_cat_volume', [
    UnitDef.linear('cfin_unit_millilitre', 'ml', 0.001),
    UnitDef.linear('cfin_unit_litre', 'L', 1),
    UnitDef.linear('cfin_unit_cubic_metre', 'm³', 1000),
    UnitDef.linear('cfin_unit_us_fluid_ounce', 'fl oz', 0.0295735296),
    UnitDef.linear('cfin_unit_us_cup', 'cup', 0.236588),
    UnitDef.linear('cfin_unit_us_pint', 'pt', 0.473176),
    UnitDef.linear('cfin_unit_us_gallon', 'gal', 3.78541178),
    UnitDef.linear('cfin_unit_uk_gallon', 'UK gal', 4.54609),
  ], 'cfin_unit_note_litre'),
  UnitCategory('cfin_unit_cat_speed', [
    UnitDef.linear('cfin_unit_metre_per_second', 'm/s', 1),
    UnitDef.linear('cfin_unit_kilometre_per_hour', 'km/h', 1 / 3.6),
    UnitDef.linear('cfin_unit_mile_per_hour', 'mph', 0.44704),
    UnitDef.linear('cfin_unit_knot', 'kn', 0.514444),
  ], 'cfin_unit_note_metre_per_second'),
  UnitCategory('cfin_unit_cat_temperature', [
    UnitDef('cfin_unit_celsius', '°C', (v) => v, (v) => v),
    UnitDef('cfin_unit_fahrenheit', '°F', (v) => (v - 32) * 5 / 9, (v) => v * 9 / 5 + 32),
    UnitDef('cfin_unit_kelvin', 'K', (v) => v - 273.15, (v) => v + 273.15),
  ], 'cfin_unit_note_celsius'),
];

/// Converts [value] from [from] to [to], both units of the same category.
double convertUnit(double value, UnitDef from, UnitDef to) => to.fromBase(from.toBase(value));
