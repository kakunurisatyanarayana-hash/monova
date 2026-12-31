// Run flutter test --dart-define=MONOVA_OFFLINE=true --dart-define=LAYOUT_FONTS=... tool/route_sweep.dart
// Replace MONOVA_OFFLINE with SIGNED_LAYOUT=true to exercise the test account.
// Add --dart-define=CHECK_FORMS=true for the add forms and keyboard pass.
// Use a directory of Android Roboto and Noto regular TTF/OTF files.
// This checks visible paragraphs and layout exceptions on route entry and at
// the end of the first scrollable. Detail routes use a placeholder record ID.
import 'dart:io';

import 'signed_fixture.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:monova_app/app/router.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('route sweep', (t) async {
    SharedPreferences.setMockInitialValues({});
    final fonts = Directory(const String.fromEnvironment('LAYOUT_FONTS'))
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.ttf') || f.path.endsWith('.otf'))
        .toList();
    expect(
      fonts,
      isNotEmpty,
      reason: 'Pass --dart-define=LAYOUT_FONTS=path/to/fonts',
    );
    final family = fonts
        .map((f) => f.uri.pathSegments.last.split('-').first)
        .toList();
    await t.runAsync(() async {
      for (int i = 0; i < fonts.length; i++) {
        final loader = FontLoader(family[i]);
        loader.addFont(
          Future.value(ByteData.sublistView(fonts[i].readAsBytesSync())),
        );
        await loader.load();
      }
    });
    final base = MonovaTheme.build(Brightness.light);
    final theme = base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamily: 'Roboto',
        fontFamilyFallback: family,
      ),
      primaryTextTheme: base.primaryTextTheme.apply(
        fontFamily: 'Roboto',
        fontFamilyFallback: family,
      ),
    );
    AgriStore.testStorage = MemoryAgriStorage();
    final container = const bool.fromEnvironment('SIGNED_LAYOUT')
        ? await signedInFixture()
        : ProviderContainer();
    const forms = bool.fromEnvironment('CHECK_FORMS');
    if (forms && !const bool.fromEnvironment('SIGNED_LAYOUT')) {
      throw StateError('Form checks require isolated test data');
    }
    const formPages = {
      '/accounts',
      '/cards',
      '/groups',
      '/groups/:id',
      '/lending',
      '/recurring',
      '/loans',
      '/birthdays',
      '/purchases',
      '/reminders',
      '/qr/invites',
      '/qr/guests/:id',
      '/property',
      '/property/:id',
      '/sip',
      '/credit-manager',
    };
    final origin = container.read(routerProvider);
    final routes = origin.configuration.routes;
    final paths = [
      for (final r in routes)
        if (r is GoRoute)
          r.path
        else
          ...r.routes.whereType<GoRoute>().map((e) => e.path),
    ];
    final router = GoRouter(routes: routes, initialLocation: '/auth');
    final old = FlutterError.onError;
    String tag = '';
    final seen = <String>{};
    final failures = <String>[];
    void log(String line) {
      if (seen.add('$tag $line')) {
        stdout.writeln('AUD $tag $line');
        if (!line.startsWith('DONE') && line != 'OPEN') {
          failures.add('$tag $line');
        }
      }
    }

    FlutterError.onError = (d) {
      log(
        'ERR ${d.exceptionAsString().split('\n').first.takeShort} ${d
                .toString()
                .split('\n')
                .where((e) => e.contains('.dart:'))
                .take(1)
                .join()
                .split('mobile/')
                .last
                .takeShort}',
      );
    };
    try {
      t.view.devicePixelRatio = 1;
      for (final width in [320.0, 1024.0, 768.0, 390.0, 1366.0]) {
        for (final lang in AppLang.values.where(
          (l) =>
              width == 320 || [AppLang.en, AppLang.te, AppLang.hi].contains(l),
        )) {
          currentLang = lang;

          final scale = width == 320
              ? 1.35
              : width == 768
              ? 1.5
              : 1.0;
          t.view.physicalSize = Size(width, 850);
          await t.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp.router(
                routerConfig: router,
                theme: width == 390 || width == 1024
                    ? MonovaTheme.build(Brightness.dark).copyWith(
                        textTheme: theme.textTheme,
                        primaryTextTheme: theme.primaryTextTheme,
                      )
                    : theme,
                builder: (c, w) => MediaQuery(
                  data: MediaQuery.of(c)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: w!,
                ),
              ),
            ),
          );
          for (final path in [
            ...paths.where((x) => x != '/voice'),
            if (paths.contains('/voice')) '/voice',
          ]) {
            if (forms && !formPages.contains(path)) continue;
            tag = '${width.toInt()}${lang.code} $path';
            log('OPEN');
            try {
              if (router.canPop()) {
                router.pop();
                await t.pump(const Duration(milliseconds: 450));
              }
              router.go(path.replaceAll(':id', '1'));
              await t.pump();
              for (int i = 0; i < 3; i++) {
                await t.pump(const Duration(milliseconds: 350));
              }
              int count = 0;
              void inspect() {
                for (final e in find.byType(RichText).evaluate()) {
                  final r = e.renderObject;
                  if (r is RenderParagraph && r.hasSize) {
                    count++;
                    if (r.didExceedMaxLines &&
                        r.text.toPlainText().trim().isNotEmpty) {
                      log(
                        'CUT ${r.text
                                .toPlainText()
                                .replaceAll('\n', ' ')
                                .takeShort}',
                      );
                    }
                  }
                }
              }

              if (forms) {
                final add = switch (path) {
                  '/qr/guests/:id' => find.text(tr('grp_guest_add')),
                  '/accounts' || '/cards' => find.text(tr('macc_add')),
                  '/property/:id' => find.text(tr('prop_add_room_short')),
                  _ => find.byType(FloatingActionButton),
                };
                if (add.evaluate().isNotEmpty) {
                  await t.ensureVisible(add.last);
                  await t.pump();
                }
                if (add.hitTestable().evaluate().isEmpty) {
                  stdout.writeln('SKIP $tag no visible add action');
                  continue;
                }
                await t.tap(add.hitTestable().last);
                for (int i = 0; i < 3; i++) {
                  await t.pump(const Duration(milliseconds: 350));
                }
              }
              inspect();
              for (final e in find.byType(Scrollable).evaluate().toList()) {
                if (!e.mounted) continue;
                final s = (e as StatefulElement).state as ScrollableState;
                if (s.position.hasContentDimensions &&
                    s.position.maxScrollExtent > 0 &&
                    s.position.axis == Axis.vertical &&
                    s.position.maxScrollExtent.isFinite) {
                  s.position.jumpTo(s.position.maxScrollExtent);
                  await t.pump();
                  inspect();
                  break;
                }
              }
              if (forms) {
                if (find.byType(BottomSheet).evaluate().isEmpty &&
                    find.byType(Dialog).evaluate().isEmpty) {
                  log('FAIL no form opened');
                  continue;
                }
                t.view.viewInsets = const FakeViewPadding(bottom: 300);
                await t.pump(const Duration(milliseconds: 400));
                inspect();
                t.view.resetViewInsets();
                await t.pump(const Duration(milliseconds: 400));
                Navigator.of(
                  t.element(find.byType(ModalBarrier).last),
                  rootNavigator: true,
                ).pop();
                await t.pumpAndSettle(
                  const Duration(milliseconds: 200),
                  EnginePhase.sendSemanticsUpdate,
                  const Duration(seconds: 3),
                );
              }
              log('DONE $count');
            } catch (e) {
              log('FAIL ${e.toString().takeShort}');
            }
          }
        }
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 30));
    } finally {
      FlutterError.onError = old;
      router.dispose();
      origin.dispose();
      container.dispose();
    }
    expect(failures, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 15)));
}

extension on String {
  String get takeShort => length > 135 ? substring(0, 135) : this;
}
