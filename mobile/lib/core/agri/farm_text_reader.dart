/// Reads a typed or pasted note and fills the farm forms, for example:
///   "gross 1000 kg, 20 bags, bag weight 0.5 kg, rate 25, daily wage 500"
/// Only numbers with a clear label are used. Nothing is guessed.
class FarmFields {
  const FarmFields({this.grossKg, this.bags, this.bagWeightKg, this.kgPer100, this.manualKg, this.ratePerKg, this.wageRupees});

  final double? grossKg;
  final int? bags;
  final double? bagWeightKg;
  final double? kgPer100;
  final double? manualKg;
  final double? ratePerKg;
  final double? wageRupees;

  bool get isEmpty => grossKg == null && bags == null && bagWeightKg == null && kgPer100 == null && manualKg == null && ratePerKg == null && wageRupees == null;
}

const _n = '(\\d+(?:\\.\\d+)?)';

double? _first(String text, List<RegExp> patterns) {
  for (final p in patterns) {
    final m = p.firstMatch(text);
    if (m != null) return double.tryParse(m.group(1)!);
  }
  return null;
}

FarmFields parseFarmText(String input) {
  final t = input.toLowerCase();

  // Gross weight: "gross 1000 kg". Quintals are converted to kg.
  final kgValue = _first(t, [RegExp('(?:gross|total weight|weight)\\D{0,12}$_n\\s*kg')]);
  final quintal = _first(t, [RegExp('(?:gross|total weight|weight)\\D{0,12}$_n\\s*(?:quintal|qtl)')]);
  final grossKg = kgValue ?? (quintal == null ? null : quintal * 100);

  // Bags: "20 bags", "bags 20", "20 sacks".
  final bagCount = _first(t, [RegExp('$_n\\s*(?:bags?|sacks?)\\b'), RegExp('(?:bags?|sacks?)\\D{0,6}$_n')]);

  // Empty bag weight: "bag weight 0.5 kg", "empty bag 0.5", "0.5 kg per bag".
  final bagWeight = _first(t, [RegExp('(?:bag weight|empty bag|per bag)\\D{0,10}$_n'), RegExp('$_n\\s*kg\\s*(?:per|each) bag')]);

  // Per 100 kg: "2 kg per 100 kg", "per 100 kg 2 kg", "tharam 2 per 100".
  final per100 = _first(t, [
    RegExp('$_n\\s*kg\\s*(?:per|for every|each)\\s*100\\s*kg'),
    RegExp('(?:per|for every|each)\\s*100\\s*kg\\D{0,8}$_n'),
    RegExp('(?:tharam|tare)\\D{0,8}$_n\\s*(?:per|each)\\s*100'),
  ]);

  // Manual total: "deduction 15 kg" (only when no per-100 rate is given).
  final manual = per100 == null ? _first(t, [RegExp('(?:deduction|tharam|tare)\\D{0,8}$_n\\s*kg')]) : null;

  final rate = _first(t, [RegExp('(?:rate|price)\\D{0,10}$_n')]);
  final wage = _first(t, [RegExp('(?:daily wage|wage|salary|pay)\\D{0,10}$_n')]);

  return FarmFields(
    grossKg: grossKg,
    bags: bagCount?.round(),
    bagWeightKg: bagWeight,
    kgPer100: per100,
    manualKg: manual,
    ratePerKg: rate,
    wageRupees: wage,
  );
}
