import 'dart:async';

import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/features/ledger/ledger_screens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monova_app/app/router.dart';
import 'package:monova_app/core/data_revision.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/ui/page_title.dart';
import 'package:monova_app/core/workspace.dart';
import 'package:monova_app/features/shell/main_shell.dart';
import 'package:monova_app/features/services/services_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('customer search survives saves and ignores stale reads', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 1200);
    addTearDown(t.view.reset);
    List<CreditAccount> records(String suffix) => [
      for (final name in ['Ravi', 'Anu', 'Sai', 'Lisa'])
        CreditAccount(
          id: name,
          name: '$name $suffix',
          phone: '',
          annualRatePercent: 0,
          compound: false,
          bills: [],
          payments: [],
        ),
    ];
    final old = Completer<List<CreditAccount>>();
    var reads = 0;
    final router = GoRouter(
      initialLocation: '/ledger',
      routes: [
        shellPage(
          path: '/ledger',
          builder: (_, _) => LedgerScreen(
            loadAccounts: () async {
              reads++;
              if (reads == 2) return old.future;
              return records(reads == 1 ? 'start' : 'new');
            },
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await t.pumpWidget(
      MaterialApp.router(
        theme: MonovaTheme.build(Brightness.light),
        routerConfig: router,
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Ravi');
    await t.pump();
    dataRevision.value++;
    await t.pump();
    expect(find.text('Ravi start'), findsOneWidget);
    dataRevision.value++;
    await t.pumpAndSettle();
    old.complete(records('old'));
    await t.pumpAndSettle();
    expect(find.text('Ravi new'), findsOneWidget);
    expect(find.text('Anu new'), findsNothing);
    expect(find.text('Ravi'), findsOneWidget);
    expect(reads, 3);
  });

  testWidgets(
    'one frame replaces the old page, preserves services query and dialog on save',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          shellPage(
            path: '/home',
            builder: (_, _) => const Scaffold(body: Text('Previous balance')),
          ),
          shellPage(
            path: '/services',
            builder: (_, _) => const ServicesScreen(),
          ),
          shellPage(
            path: '/staff',
            builder: (_, _) => const Scaffold(body: Text('Employee screen')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await t.pumpWidget(
        MaterialApp.router(
          theme: MonovaTheme.build(Brightness.dark),
          routerConfig: router,
        ),
      );
      await t.pumpAndSettle();
      router.push('/services');
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      expect(find.text('Previous balance'), findsNothing);
      await t.enterText(find.byType(TextField), 'TDS');
      await t.pump();
      expect(find.text(tr('staff_title')), findsOneWidget);
      final ctx = t.element(find.byType(TextField));
      showDialog<void>(
        context: ctx,
        builder: (_) => const AlertDialog(title: Text('Open dialog')),
      );
      await t.pumpAndSettle();
      dataRevision.value++;
      await t.pumpAndSettle();
      expect(find.text('Open dialog'), findsOneWidget);
      Navigator.of(ctx, rootNavigator: true).pop();
      await t.pumpAndSettle();
      await t.tap(find.text(tr('staff_title')));
      await t.pumpAndSettle();
      expect(find.text('Employee screen'), findsOneWidget);
      router.pop();
      await t.pumpAndSettle();
      expect(find.text('TDS'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'phone and wide workspace navigation with large text and translated labels',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final language = currentLang;
      addTearDown(() {
        currentLang = language;
        t.view.reset();
      });
      t.view.devicePixelRatio = 1;
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          ShellRoute(
            builder: (_, _, child) => MainShell(child: child),
            routes: [
              shellPage(
                path: '/home',
                builder: (_, _) => const Scaffold(body: Text('Home content')),
              ),
              shellPage(
                path: '/services',
                builder: (_, _) =>
                    const Scaffold(body: Text('Service content')),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      for (final width in [320.0, 768.0, 900.0, 1190.0, 1440.0]) {
        t.view.physicalSize = Size(width, 800);
        for (final lang in AppLang.values) {
          currentLang = lang;
          await t.pumpWidget(
            ProviderScope(
              overrides: [
                workspaceProvider.overrideWith(
                  (ref) async => Workspace.commercial,
                ),
              ],
              child: MaterialApp.router(
                routerConfig: router,
                theme: MonovaTheme.build(Brightness.light),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(1.5 + lang.index / 1000),
                  ),
                  child: Directionality(
                    textDirection: lang == AppLang.ur
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    child: child!,
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(find.text('Home content'), findsOneWidget);
          expect(t.takeException(), isNull, reason: '$width $lang');
          if (width == 320 && lang == AppLang.en) {
            router.push('/services');
            await t.pumpAndSettle();
            final homeIcon = t.widget<Icon>(
              find.byIcon(Icons.home_rounded).first,
            );
            expect(
              homeIcon.color,
              t.element(find.byIcon(Icons.home_rounded).first).monova.muted,
            );
            router.pop();
            await t.pumpAndSettle();
          }
          if (width == 1440 && lang == AppLang.en) {
            router.push('/services');
            await t.pumpAndSettle();
            expect(find.text('Service content'), findsOneWidget);
            // Large text can put the sidebar row outside the ListView cache.
            expect(
              t.widget<MonovaPageTitle>(find.byType(MonovaPageTitle)).text,
              contains(tr('nav_all_services')),
            );
            await t.tap(find.text(tr('shell_dashboard')).first);
            await t.pumpAndSettle();
            expect(find.text('Home content'), findsOneWidget);
          }
        }
      }
    },
  );
}
