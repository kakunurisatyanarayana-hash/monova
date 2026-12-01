import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/fatigue_assessment.dart';
import 'package:monova_app/core/health_assessment.dart';
import 'package:monova_app/core/health_plan.dart';
import 'package:monova_app/core/health_summary.dart';

List<String> names(List<ExerciseIdea> ideas) => [for (final i in ideas) i.name];

void main() {
  goalTests();
  test('an overweight adult gets longer walks and cycling or swimming', () {
    final ideas = exerciseIdeas(category: BmiCategory.overWeight, activity: ActivityLevel.light, areas: {});
    expect(ideas.firstWhere((i) => i.name == 'Brisk walk').how, contains('45 min'));
    expect(names(ideas), contains('Cycling or swimming'));
  });

  test('an underweight adult is advised strength training to build muscle, not cardio-only', () {
    final ideas = exerciseIdeas(category: BmiCategory.underWeight, activity: ActivityLevel.light, areas: {});
    final strength = ideas.firstWhere((i) => i.name == 'Strength training');
    expect(strength.why, contains('healthy weight gain'));
  });

  test('a low-activity person starts with a daily walk and chair exercises', () {
    final ideas = exerciseIdeas(category: BmiCategory.normal, activity: ActivityLevel.low, areas: {});
    expect(names(ideas), containsAll(['Daily walk', 'Chair sit-to-stand']));
  });

  test('marked belly and hip areas add matching exercises', () {
    final ideas = exerciseIdeas(category: BmiCategory.overWeight, activity: ActivityLevel.light, areas: {'Belly', 'Hips'});
    expect(names(ideas), containsAll(['Core: plank and dead bug', 'Glute bridge and step-ups']));
  });

  test('moderate or high fatigue puts gentle stretching first and keeps effort light', () {
    final ideas = exerciseIdeas(category: BmiCategory.normal, activity: ActivityLevel.moderate, areas: {}, fatigue: FatigueLevel.moderate);
    expect(ideas.first.name, 'Gentle stretching or yoga');
  });

  test('a child gets active play and not adult exercise targets', () {
    final ideas = exerciseIdeas(category: null, activity: ActivityLevel.light, areas: {}, isAdult: false);
    expect(ideas.single.name, 'Play and active games');
  });

  test('each marked area has its own honest tip, and none promises fat loss from one spot', () {
    for (final a in ['Belly', 'Hips', 'Thighs', 'Arms', 'Chest']) {
      expect(areaTip(a), isNotEmpty);
    }
    expect(areaTip('Belly'), contains('cannot burn fat from one spot'));
  });

  test('food tips differ for underweight and overweight', () {
    expect(foodTips(BmiCategory.underWeight).any((t) => t.contains('nuts')), isTrue);
    expect(foodTips(BmiCategory.overWeight).any((t) => t.contains('sugary drinks')), isTrue);
  });

  test('weekly goals are realistic: walks, two strength sessions, sleep', () {
    final goals = weeklyGoals(activity: ActivityLevel.low);
    expect(goals.firstWhere((g) => g.label == 'Walks').target, 4);
    expect(goals.firstWhere((g) => g.label == 'Strength sessions').target, 2);
  });
}

void goalTests() {
  test('a goal at the current weight changes nothing', () {
    final p = goalPlan(heightCm: 170, weightKg: 70, goalKg: 70);
    expect(p.kgToChange, 0);
    expect(p.weeksFast, 0);
    expect(p.weeksSlow, 0);
  });

  test('losing 10 kg at a safe pace takes 20 to 40 weeks', () {
    final p = goalPlan(heightCm: 170, weightKg: 80, goalKg: 70);
    expect(p.kgToChange, closeTo(10, 0.001));
    expect(p.weeksFast, 20);
    expect(p.weeksSlow, 40);
    expect(p.categoryNow, BmiCategory.overWeight);
    expect(p.categoryGoal, BmiCategory.normal);
  });

  test('a goal below the healthy range is shown as a bigger change, not hidden', () {
    final p = goalPlan(heightCm: 170, weightKg: 70, goalKg: 50);
    expect(p.categoryGoal, BmiCategory.underWeight);
    expect(p.kgToChange, 20);
  });

  test('gaining weight gives a negative change', () {
    final p = goalPlan(heightCm: 170, weightKg: 50, goalKg: 55);
    expect(p.kgToChange, -5);
    expect(p.weeksFast, 10);
  });
}
