import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/income_tax.dart';

/// Hand-worked figures for each tax year. The same salary gives different tax in different years.
void main() {
  final fy2425 = taxYears.firstWhere((y) => y.financialYear == 'FY 2024-25');
  final fy2526 = taxYears.firstWhere((y) => y.financialYear == 'FY 2025-26');

  test('the years are listed newest first, with their assessment years', () {
    expect(taxYears.map((y) => y.label).toList(), [
      'FY 2026-27 (AY 2027-28)',
      'FY 2025-26 (AY 2026-27)',
      'FY 2024-25 (AY 2025-26)',
    ]);
  });

  test('FY 2024-25 new regime: salary 10 lakh, taxable 9.25 lakh, tax 42,500 plus cess 1,700 = 44,200', () {
    final r = newRegimeResult(const TaxInputs(salary: 1000000), year: fy2425);
    expect(r.taxable, 925000);
    expect(r.breakdown.slabTax, 42500);
    expect(r.total, 44200);
  });

  test('FY 2024-25 new regime: taxable 7 lakh gets the 25,000 rebate, so no tax', () {
    final r = newRegimeResult(const TaxInputs(salary: 775000), year: fy2425);
    expect(r.taxable, 700000);
    expect(r.total, 0);
  });

  test('FY 2025-26 new regime: the same salary, taxable 9.25 lakh, is within the 12 lakh rebate, so no tax', () {
    final r = newRegimeResult(const TaxInputs(salary: 1000000), year: fy2526);
    expect(r.taxable, 925000);
    expect(r.breakdown.slabTax, 32500);
    expect(r.total, 0);
  });

  test('the old regime is the same in every year listed', () {
    const inputs = TaxInputs(salary: 1500000, section80c: 150000);
    final a = oldRegimeResult(inputs, year: fy2425);
    final b = oldRegimeResult(inputs, year: fy2526);
    expect(a.total, b.total);
    expect(a.taxable, b.taxable);
  });
}
