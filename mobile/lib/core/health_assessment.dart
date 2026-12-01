import 'dart:math' as math;

/// Body mass index and the general health notes that go with it. Pure Dart, no network, nothing is stored.
///
/// This is information, not a diagnosis. BMI does not measure body fat directly and does not show where fat is stored.
/// The waist-to-height ratio is an extra, optional signal for fat around the middle.
enum BmiCategory { underWeight, normal, overWeight, obeseI, obeseII }

/// Adult BMI bands (WHO). Children and teenagers need age-specific charts, so the screen says so.
double bmiOf({required double weightKg, required double heightCm}) {
  final m = heightCm / 100;
  return weightKg / (m * m);
}

BmiCategory categoryOf(double bmi) {
  if (bmi < 18.5) return BmiCategory.underWeight;
  if (bmi < 25) return BmiCategory.normal;
  if (bmi < 30) return BmiCategory.overWeight;
  if (bmi < 35) return BmiCategory.obeseI;
  return BmiCategory.obeseII;
}

String categoryLabel(BmiCategory c) => switch (c) {
      BmiCategory.underWeight => 'Under weight',
      BmiCategory.normal => 'Healthy weight',
      BmiCategory.overWeight => 'Over weight',
      BmiCategory.obeseI => 'Obese (class I)',
      BmiCategory.obeseII => 'Obese (class II and above)',
    };

/// The weight range that gives a healthy BMI (18.5 to 24.9) for this height.
({double minKg, double maxKg}) healthyWeightRange(double heightCm) {
  final m2 = math.pow(heightCm / 100, 2).toDouble();
  return (minKg: 18.5 * m2, maxKg: 24.9 * m2);
}

/// Waist divided by height. Above 0.5 is a common warning sign for fat around the middle.
double waistToHeightRatio({required double waistCm, required double heightCm}) => waistCm / heightCm;

/// What the result means in plain words. Never a diagnosis.
String riskNote(BmiCategory c) => switch (c) {
      BmiCategory.underWeight =>
        'Being under the healthy range can mean too little energy or nutrients for your body. It can affect strength, immunity and bone health.',
      BmiCategory.normal =>
        'Your weight is in the range most linked with lower risk of weight-related illness. Keeping it steady matters more than the number itself.',
      BmiCategory.overWeight =>
        'Extra weight raises the chance of high blood pressure, diabetes and joint strain over time. Small changes usually help.',
      BmiCategory.obeseI =>
        'At this level the risk of high blood pressure, diabetes, heart disease and joint problems is clearly higher. A doctor can help you make a plan.',
      BmiCategory.obeseII =>
        'At this level the health risks are high. Please see a doctor soon, who can check blood pressure, blood sugar and cholesterol and help you plan next steps.',
    };

/// Practical next steps for the category. Written for a general audience; not medical advice.
List<String> suggestionsFor(BmiCategory c) => switch (c) {
      BmiCategory.underWeight => [
          'Eat regular meals with protein, dal, eggs, milk or paneer, and whole grains.',
          'Add strength exercises (bodyweight or light weights) two or three times a week.',
          'If weight keeps dropping without a reason, see a doctor.',
        ],
      BmiCategory.normal => [
          'Keep up the routine: at least 150 minutes of brisk walking or similar activity a week.',
          'Fill half the plate with vegetables and fruit, and limit sugary drinks.',
          'Check your weight every few weeks, not every day.',
        ],
      BmiCategory.overWeight => [
          'Aim for a slow, steady loss of about 0.5 kg a week by eating a little less and moving more.',
          'Walk daily and add strength work twice a week.',
          'Cut sugary drinks, fried snacks and large portions at night first.',
          'Sleep 7 to 8 hours; poor sleep makes hunger harder to control.',
        ],
      BmiCategory.obeseI || BmiCategory.obeseII => [
          'Book a check-up for blood pressure, blood sugar (HbA1c) and cholesterol.',
          'Start with short daily walks and build up slowly, especially if you have not been active.',
          'Work with a doctor or dietitian on a meal plan that you can keep up.',
          'Set small goals, such as 5 to 7 percent of body weight over several months.',
        ],
    };

/// Extra note based on the waist measurement, if one was entered.
String? waistNote(double ratio) {
  if (ratio >= 0.6) {
    return 'Your waist is large for your height. This is a stronger sign of fat around the middle, and it raises health risk.';
  }
  if (ratio > 0.5) {
    return 'Your waist is a little above the usual limit for your height (about half your height). Watch this number as you change your habits.';
  }
  return 'Your waist is within the usual limit for your height.';
}

/// Notes that always apply and must be shown with the result.
const disclaimer =
    'This is general information, not a medical diagnosis. BMI does not measure body fat or show where it sits. '
    'Talk to a doctor before starting a diet or exercise plan, especially if you are pregnant, have a health condition, or are under 18 (children need age-based charts).';
