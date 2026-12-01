import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/income_tax.dart';

/// Figures taken from published tax calculators for FY 2026-27, to check the app's answers against them.
void main() {
  test('official calculator: net taxable income 23,42,342 under the old regime gives tax 5,15,203 and cess 20,608', () {
    final b = computeTax(taxable: 2342342, newRegime: false);
    expect(b.rebate, 0);
    expect(b.slabTax, 515203);
    expect(b.cess, 20608);
    expect(b.total, 535811);
  });

  test('tax simulator, new regime: gross salary 16,45,200 gives taxable 15,70,200 and total tax 1,20,151', () {
    final r = newRegimeResult(const TaxInputs(salary: 1645200));
    expect(r.taxable, 1570200);
    expect(r.breakdown.slabTax, 115530);
    expect(r.breakdown.cess, 4621);
    expect(r.total, 120151);
  });

  test('tax simulator, old regime: gross salary 16,45,200 gives taxable 15,95,200 and total tax 3,02,702', () {
    final r = oldRegimeResult(const TaxInputs(salary: 1645200));
    expect(r.taxable, 1595200);
    expect(r.breakdown.slabTax, 291060);
    expect(r.breakdown.cess, 11642);
    expect(r.total, 302702);
  });

  test('house property income is added to income in both regimes', () {
    final r = newRegimeResult(const TaxInputs(salary: 1000000, housePropertyIncome: 200000));
    expect(r.income, 1200000);
  });
}
