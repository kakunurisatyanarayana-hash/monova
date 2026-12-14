import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:monova_app/core/api_client.dart';
import 'package:monova_app/core/notification_store.dart';
import 'package:monova_app/data/finance_repository.dart';
import 'package:monova_app/data/models.dart';
import 'package:monova_app/state/providers.dart';

class _Accounts extends FinanceRepository {
  _Accounts() : super(ApiClient(tokens: MemoryTokenStore()));
  bool fail = false;
  final session = const AuthSession(
    accessToken: 'test-access-secret',
    refreshToken: 'test-refresh-secret',
    user: UserProfile(
      id: 'user',
      email: 'user@example.test',
      phoneNumber: null,
      displayName: 'Test user',
      baseCurrency: 'INR',
    ),
  );
  @override
  Future<AuthSession> login(String email, String password) async {
    if (fail) throw StateError('Refused');
    return session;
  }

  @override
  Future<AuthSession> register(
    String email,
    String name,
    String password,
  ) async => login(email, password);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('successful account access creates notices without an approval gate or credentials in history', () async {
    SharedPreferences.setMockInitialValues({});
    final accounts = _Accounts();
    final container = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(accounts),
        tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(sessionProvider.notifier);
    await Future<void>.delayed(Duration.zero);
    await controller.register(
      'user@example.test',
      'Test user',
      'test-password',
    );
    expect(container.read(sessionProvider).isSignedIn, isTrue);
    await controller.login('user@example.test', 'test-password');
    expect(await NotificationStore.load(), hasLength(2));
    accounts.fail = true;
    await expectLater(
      controller.login('user@example.test', 'wrong-password'),
      throwsStateError,
    );
    final history = await NotificationStore.load();
    expect(history, hasLength(2));
    final text = jsonEncode([for (final n in history) n.toJson()]);
    expect(text, isNot(contains('test-access-secret')));
    expect(text, isNot(contains('test-refresh-secret')));
    expect(text, isNot(contains('test-password')));
  });
}
