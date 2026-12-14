import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/local_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('readList sees a changed saved value straight away', () async {
    SharedPreferences.setMockInitialValues({'k': '[{"a":1}]'});
    final store = await LocalStore.open();
    expect(store.readList('k').single['a'], 1);

    // A direct write, not through writeList, must still be seen.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('k', '[{"a":2}]');
    expect(store.readList('k').single['a'], 2);
  });

  test('changing a result does not change what the next read returns', () async {
    SharedPreferences.setMockInitialValues({'k': '[{"a":1,"nested":{"b":[1,2]}}]'});
    final store = await LocalStore.open();
    final first = store.readList('k');
    first.single['a'] = 99;
    ((first.single['nested'] as Map)['b'] as List).add(3);

    final second = store.readList('k');
    expect(second.single['a'], 1);
    expect(second.single['nested'], {
      'b': [1, 2],
    });
  });

  test('a damaged list still reads as empty, and strict mode still throws', () async {
    SharedPreferences.setMockInitialValues({'k': 'not json'});
    final store = await LocalStore.open();
    expect(store.readList('k'), isEmpty);
    expect(() => store.readList('k', strict: true), throwsA(anything));
  });
}
