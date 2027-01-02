import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monova_app/core/business/business_profile.dart';
import 'package:monova_app/core/entry_store.dart';
import 'package:monova_app/core/format.dart';
import 'package:monova_app/core/record_book.dart';
import 'package:monova_app/features/home/book_picker.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/home/home_screen.dart';
import 'package:monova_app/features/home/dashboard_view.dart';
import 'package:monova_app/features/settings/business_type_row.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'a profile change replaces the first actions and keeps saved totals',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await EntryStore.saveEntries([
        MoneyEntry(
          id: 'id',
          income: true,
          title: 'Sale',
          category: 'Sale',
          cents: 12500,
          date: DateTime.now(),
        ),
      ]);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Future<void> render() async {
        for (var frame = 0; frame < 10; frame++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          ShellRoute(
            builder: (context, state, child) => Scaffold(body: child),
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardAccountsProvider.overrideWithValue(() async => []),
          ],
          child: MaterialApp.router(
            theme: MonovaTheme.build(Brightness.light),
            routerConfig: router,
          ),
        ),
      );
      await render();
      expect(find.text(tr('shell_record_spending')), findsOneWidget);
      expect(
        tester.getBottomLeft(find.text(money(125)).first).dy,
        lessThan(390),
      );
      await tester.tap(find.text(businessKindLabel(BusinessKind.personal)));
      await render();
      await tester.tap(
        find.text(businessKindLabel(BusinessKind.restaurant)).last,
      );
      await render();
      expect(await BusinessProfileStore.load(), BusinessKind.restaurant);
      expect(find.text(tr('trade_billing')), findsOneWidget);
      expect(find.text(tr('trade_tables')), findsOneWidget);
      expect(find.text(tr('shell_record_spending')), findsNothing);
      expect(find.text(tr('nav_all_services')), findsOneWidget);
      expect(find.text(money(125)), findsWidgets);
      expect((await EntryStore.loadEntries()).single.id, 'id');
      addTearDown(() => RecordBook.selected.value = RecordBook.original);
      for (final target in [
        RecordBook.business,
        RecordBook.personal,
        RecordBook.original,
      ]) {
        await tester.tap(find.byType(BookPicker));
        await render();
        final option = find.text(bookLabel(target)).last;
        await tester.ensureVisible(option);
        await tester.tap(option);
        await render();
        if (target == RecordBook.business) {
          await tester.tap(
            find.text(businessKindLabel(BusinessKind.shop)).last,
          );
          await render();
        }
        expect(RecordBook.current, target);
        expect(find.byType(BookPicker), findsOneWidget);
        expect(find.text(tr('book_pick')), findsNothing);
        expect(
          find.text(money(125)),
          target == RecordBook.original ? findsWidgets : findsNothing,
        );
      }
      expect(find.text(tr('trade_tables')), findsOneWidget);
    },
  );
  testWidgets('balance load failures keep actions available and allow retry', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    var attempts = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardAccountsProvider.overrideWithValue(() async {
            if (++attempts == 1) throw StateError('Unavailable');
            return [];
          }),
        ],
        child: MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: const Scaffold(
            body: SingleChildScrollView(child: DashboardView()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(tr('shell_record_income')), findsOneWidget);
    expect(find.text(tr('nav_all_services')), findsOneWidget);
    expect(find.text(tr('home_net_position')), findsNothing);
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text(tr('home_net_position')), findsOneWidget);
  });
  testWidgets(
    'all profiles fit narrow screens with enlarged labels in all languages',
    (tester) async {
      final original = currentLang;
      addTearDown(() => currentLang = original);
      for (final language in AppLang.values) {
        currentLang = language;
        for (final kind in BusinessKind.values) {
          await tester.pumpWidget(
            MaterialApp(
              theme: MonovaTheme.build(Brightness.dark),
              home: Scaffold(
                body: MediaQuery(
                  data: const MediaQueryData(
                    textScaler: TextScaler.linear(1.4),
                  ),
                  child: SingleChildScrollView(
                    child: SizedBox(
                      width: 288,
                      child: DashboardQuickActions(kind: kind),
                    ),
                  ),
                ),
              ),
            ),
          );
          expect(find.text(tr('nav_all_services')), findsOneWidget);
          expect(tester.takeException(), isNull, reason: '$kind $language');
        }
      }
    },
  );
}
