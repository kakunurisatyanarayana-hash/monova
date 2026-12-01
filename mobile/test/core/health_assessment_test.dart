import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/health_assessment.dart';

void main() {
  group('BMI calculation', () {
    test('weight divided by height squared', () {
      expect(bmiOf(weightKg: 72, heightCm: 160), closeTo(28.125, 0.001));
      expect(bmiOf(weightKg: 50, heightCm: 170), closeTo(17.301, 0.001));
    });

    test('height in centimetres is converted to metres first', () {
      expect(bmiOf(weightKg: 70, heightCm: 175), closeTo(22.857, 0.001));
    });
  });

  group('WHO category boundaries', () {
    test('each boundary falls into the higher band', () {
      expect(categoryOf(18.49), BmiCategory.underWeight);
      expect(categoryOf(18.5), BmiCategory.normal);
      expect(categoryOf(24.99), BmiCategory.normal);
      expect(categoryOf(25), BmiCategory.overWeight);
      expect(categoryOf(29.99), BmiCategory.overWeight);
      expect(categoryOf(30), BmiCategory.obeseI);
      expect(categoryOf(34.99), BmiCategory.obeseI);
      expect(categoryOf(35), BmiCategory.obeseII);
    });

    test('very low and very high values stay in the outer bands', () {
      expect(categoryOf(10), BmiCategory.underWeight);
      expect(categoryOf(60), BmiCategory.obeseII);
    });

    test('the example from the spec: 160 cm and 72 kg is overweight', () {
      final bmi = bmiOf(weightKg: 72, heightCm: 160);
      expect(categoryOf(bmi), BmiCategory.overWeight);
    });
  });

  group('healthy weight range', () {
    test('gives the weights that give a BMI of 18.5 to 24.9 for the height', () {
      final r = healthyWeightRange(170);
      expect(r.minKg, closeTo(53.5, 0.1));
      expect(r.maxKg, closeTo(72.0, 0.1));
      // Both ends of the range give the healthy BMI bands.
      expect(categoryOf(bmiOf(weightKg: r.minKg, heightCm: 170)), BmiCategory.normal);
      expect(categoryOf(bmiOf(weightKg: r.maxKg, heightCm: 170)), BmiCategory.normal);
    });
  });

  group('waist-to-height ratio', () {
    test('divides the waist by the height', () {
      expect(waistToHeightRatio(waistCm: 95, heightCm: 160), closeTo(0.594, 0.001));
    });

    test('above half the height is flagged, and a large waist gets the stronger note', () {
      expect(waistNote(0.45), contains('within the usual limit'));
      expect(waistNote(0.52), contains('a little above'));
      expect(waistNote(0.6), contains('stronger sign'));
    });
  });

  group('messages and suggestions', () {
    test('every category has a note and at least two suggestions', () {
      for (final c in BmiCategory.values) {
        expect(riskNote(c), isNotEmpty);
        expect(suggestionsFor(c).length, greaterThanOrEqualTo(2));
      }
    });

    test('suggestions never recommend crash diets or supplements', () {
      final all = [for (final c in BmiCategory.values) ...suggestionsFor(c)].join(' ').toLowerCase();
      expect(all, isNot(contains('supplement')));
      expect(all, isNot(contains('detox')));
      expect(all, isNot(contains('crash')));
    });

    test('the disclaimer says it is not a diagnosis and that BMI does not show where fat sits', () {
      expect(disclaimer, contains('not a medical diagnosis'));
      expect(disclaimer, contains('does not measure body fat'));
    });
  });
}
