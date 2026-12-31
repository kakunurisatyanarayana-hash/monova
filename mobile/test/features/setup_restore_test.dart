import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:monova_app/core/profile_store.dart';
import 'package:monova_app/core/local_store.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/setup/setup_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('a returning user restores before entering a profile', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final router = GoRouter(
      initialLocation: '/setup',
      routes: [
        GoRoute(path: '/setup', builder: (_, _) => const SetupScreen()),
        GoRoute(
          path: '/backup',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () async {
                final store = await LocalStore.open();
                await store.writeList(profileKey, [
                  const LocalProfile(name: 'Restored shop').toJson(),
                  const LocalProfile(name: 'Older profile in backup').toJson(),
                ]);
                if (context.mounted) context.pop();
              },
              child: const Text('Finish restore'),
            ),
          ),
        ),
        GoRoute(
          path: '/home',
          builder: (_, _) => const Scaffold(body: Text('Restored dashboard')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: MonovaTheme.build(Brightness.light),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Restore after reinstalling'));
    await tester.tap(find.text('Restore after reinstalling'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish restore'));
    await tester.pumpAndSettle();
    expect(find.text('Restored dashboard'), findsOneWidget);
    expect((await loadProfile())!.name, 'Restored shop');
    final restoredRows = (await LocalStore.open()).readList(profileKey);
    expect(
      restoredRows.length,
      2,
      reason: 'Opening the restored dashboard must not rewrite backup contents',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 300));
  });
}
