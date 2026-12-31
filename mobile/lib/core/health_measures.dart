/// Unit conversions, input checks, waist and hip measures, and the Asian Indian BMI bands.
/// Pure Dart. Nothing here is a diagnosis.
library;

// ---- Conversions (metric and imperial) ----

double feetInchesToCm({required int feet, required double inches}) => (feet * 12 + inches) * 2.54;

double poundsToKg(double pounds) => pounds * 0.45359237;

double kgToPounds(double kg) => kg / 0.45359237;

// ---- Input checks: each returns a plain message when the value is not usable, otherwise null ----

String? checkAge(int age) => age < 1 || age > 120 ? 'Age should be between 1 and 120.' : null;

String? checkHeightCm(double cm) => cm < 100 || cm > 250 ? 'Height should be between 100 and 250 cm (3 ft 3 in to 8 ft 2 in).' : null;

String? checkWeightKg(double kg) => kg < 20 || kg > 300 ? 'Weight should be between 20 and 300 kg (44 to 661 lb).' : null;

String? checkWaistCm(double cm) => cm < 40 || cm > 200 ? 'Waist should be between 40 and 200 cm.' : null;

String? checkHipCm(double cm) => cm < 50 || cm > 200 ? 'Hip should be between 50 and 200 cm.' : null;

// ---- Waist and hip ----

double waistToHipRatio({required double waistCm, required double hipCm}) => waistCm / hipCm;

/// WHO cut-offs for increased risk from fat around the middle. Men: waist above 102 cm or waist-to-hip above 0.90.
/// Women: waist above 88 cm or waist-to-hip above 0.85.
bool highWaist({required bool male, required double waistCm}) => male ? waistCm > 102 : waistCm > 88;

bool highWaistToHip({required bool male, required double ratio}) => male ? ratio > 0.90 : ratio > 0.85;

// ---- Asian Indian BMI bands ----
// Asian populations, including Indians, develop diabetes and heart disease at lower BMI than the WHO bands suggest.
// The cut-offs used here (23 and 25) are the commonly cited Asian values. They must be confirmed against ICMR guidance
// before a release. They are shown separately from the WHO result, never mixed with it.

enum AsianBmiBand { underWeight, normal, overweight, obese }

AsianBmiBand asianBandOf(double bmi) {
  if (bmi < 18.5) return AsianBmiBand.underWeight;
  if (bmi < 23) return AsianBmiBand.normal;
  if (bmi < 25) return AsianBmiBand.overweight;
  return AsianBmiBand.obese;
}

String asianBandLabel(AsianBmiBand b) => switch (b) {
      AsianBmiBand.underWeight => 'Under weight',
      AsianBmiBand.normal => 'Healthy weight',
      AsianBmiBand.overweight => 'Above the Asian healthy range',
      AsianBmiBand.obese => 'Obese for Asian populations',
    };

/// Abdominal obesity limits from the 2009 Indian expert consensus (Asian Indians): waist 90 cm or more for men,
/// 80 cm or more for women. Shown separately from the WHO limits above.
bool highWaistIndian({required bool male, required double waistCm}) => male ? waistCm >= 90 : waistCm >= 80;
