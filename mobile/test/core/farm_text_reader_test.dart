import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/farm_text_reader.dart';

void main() {
  test('reads a labelled crop note into the lot fields', () {
    final f = parseFarmText('gross 1000 kg, 20 bags, bag weight 0.5 kg, rate 25');
    expect(f.grossKg, 1000);
    expect(f.bags, 20);
    expect(f.bagWeightKg, 0.5);
    expect(f.ratePerKg, 25);
  });

  test('reads a per-100-kg deduction and does not also read a manual one', () {
    final f = parseFarmText('gross 1000 kg, 2 kg per 100 kg deduction');
    expect(f.kgPer100, 2);
    expect(f.manualKg, isNull);
  });

  test('reads a manual total when no per-100 rate is given', () {
    final f = parseFarmText('gross 800 kg, deduction 15 kg');
    expect(f.manualKg, 15);
    expect(f.kgPer100, isNull);
  });

  test('quintals are converted to kilograms', () {
    expect(parseFarmText('total weight 2 quintal').grossKg, 200);
  });

  test('a labelled wage is read, and an unlabelled number is not guessed', () {
    expect(parseFarmText('daily wage 500').wageRupees, 500);
    expect(parseFarmText('there were 12 people').isEmpty, isTrue);
  });
}
