import 'dart:math';

/// Annual estimates for resident salary-only cases. Input and output in paise.
/// A manual annual liability can be supplied for cases outside this model.
class SalaryTax {
  static int year(DateTime d) => d.month < 4 ? d.year - 1 : d.year;
  static int months(DateTime d) => d.month < 4 ? 4 - d.month : 16 - d.month;
  static int calculate(
    int salary, {
    required bool old,
    int relief = 0,
    required int year,
  }) {
    if (![2025, 2026].contains(year) ||
        salary <= 0 ||
        relief < 0 ||
        relief > salary ||
        (!old && relief != 0)) {
      throw ArgumentError('salary');
    }
    final taxable = max(
      0,
      ((salary - relief + 500) ~/ 1000) * 10 - (old ? 50000 : 75000),
    );
    if (taxable > 5000000) throw ArgumentError('surcharge');
    if (taxable <= (old ? 500000 : 1200000)) return 0;
    final slabs = old
        ? [(250000, 0), (500000, 5), (1000000, 20), (5000000, 30)]
        : [
            (400000, 0),
            (800000, 5),
            (1200000, 10),
            (1600000, 15),
            (2000000, 20),
            (2400000, 25),
            (5000000, 30),
          ];
    int low = 0, tax = 0;
    for (final (high, rate) in slabs) {
      if (taxable <= low) break;
      tax += (min(taxable, high) - low) * rate;
      low = high;
    }
    if (!old) tax = min(tax, (taxable - 1200000) * 100);
    // 4% cess, round to rupees and then nearest ten.
    return (((tax * 104 + 5000) ~/ 10000 + 5) ~/ 10) * 1000;
  }

  static int installment(int annual, int withheld, int count) {
    if (count < 1 || count > 12 || annual < 0 || withheld < 0) {
      throw ArgumentError('tds');
    }
    final due = max(0, annual - withheld);
    return count == 1
        ? due
        : min(due, ((due + 50 * count) ~/ (100 * count)) * 100);
  }

  static int profession(String state, int wages, DateTime d) {
    final seasonal = d.month == 2 ? 30000 : 20000;
    return switch (state) {
      'ap' || 'tg' =>
        wages <= 1500000
            ? 0
            : wages <= 2000000
            ? 15000
            : 20000,
      'ka' => wages >= 2500000 ? seasonal : 0,
      'mhMen' =>
        wages <= 750000
            ? 0
            : wages <= 1000000
            ? 17500
            : seasonal,
      'mhWomen' => wages > 2500000 ? seasonal : 0,
      'gj' => wages > 1200000 ? 20000 : 0,
      _ => 0,
    };
  }
}
