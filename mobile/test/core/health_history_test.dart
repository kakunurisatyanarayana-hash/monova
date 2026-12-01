import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/health_history.dart';
import 'package:shared_preferences/shared_preferences.dart';

HealthEntry entry(String id, DateTime when, {double weight = 72, double? waist}) => HealthEntry(
      id: id,
      savedAt: when,
      age: 28,
      male: true,
      heightCm: 160,
      weightKg: weight,
      activity: 'low',
      bmi: weight / 2.56,
      waistCm: waist,
      fatigueScore: 4,
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('a saved check is kept on this phone and comes back with every field', () async {
    final history = HealthHistory();
    final saved = entry('a', DateTime.utc(2026, 1, 5), waist: 95);
    await history.save(saved);

    final back = (await history.load()).single;
    expect(back.id, 'a');
    expect(back.weightKg, 72);
    expect(back.waistCm, 95);
    expect(back.fatigueScore, 4);
    expect(back.bmi, closeTo(saved.bmi, 0.0001));
  });

  test('the list is newest first', () async {
    final history = HealthHistory();
    await history.save(entry('old', DateTime.utc(2026, 1, 1)));
    await history.save(entry('new', DateTime.utc(2026, 3, 1)));
    await history.save(entry('mid', DateTime.utc(2026, 2, 1)));
    expect((await history.load()).map((e) => e.id), ['new', 'mid', 'old']);
  });

  test('editing replaces the entry with the same id, and does not add a second one', () async {
    final history = HealthHistory();
    await history.save(entry('a', DateTime.utc(2026, 1, 5), weight: 72));
    await history.save(entry('a', DateTime.utc(2026, 1, 5), weight: 70));
    final list = await history.load();
    expect(list.length, 1);
    expect(list.single.weightKg, 70);
  });

  test('deleting removes only that entry', () async {
    final history = HealthHistory();
    await history.save(entry('a', DateTime.utc(2026, 1, 1)));
    await history.save(entry('b', DateTime.utc(2026, 1, 2)));
    await history.delete('a');
    expect((await history.load()).map((e) => e.id), ['b']);
  });

  test('an empty history loads as an empty list, not an error', () async {
    expect(await HealthHistory().load(), isEmpty);
  });

  test('progress message: losing at least half a kilo is called progress', () {
    final entries = [entry('a', DateTime.utc(2026, 1, 1), weight: 72), entry('b', DateTime.utc(2026, 2, 1), weight: 71.4)];
    expect(progressMessage(entries), startsWith('Wonderful progress!'));
  });

  test('progress message: a small change is described as steady, and a gain is described neutrally', () {
    final steady = [entry('a', DateTime.utc(2026, 1, 1), weight: 72), entry('b', DateTime.utc(2026, 2, 1), weight: 72.2)];
    expect(progressMessage(steady), contains('stayed steady'));
    final up = [entry('a', DateTime.utc(2026, 1, 1), weight: 72), entry('b', DateTime.utc(2026, 2, 1), weight: 73)];
    expect(progressMessage(up), contains('That is normal over time'));
  });

  test('progress message: with fewer than two checks it asks for more', () {
    expect(progressMessage([entry('a', DateTime.utc(2026, 1, 1))]), contains('Save a few checks'));
  });
}
