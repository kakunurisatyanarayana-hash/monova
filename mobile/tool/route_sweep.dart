// Run flutter test --dart-define=MONOVA_OFFLINE=true --dart-define=LAYOUT_FONTS=... tool/route_sweep.dart
// Use a directory of Android Roboto and Noto regular TTF/OTF files.
// This checks visible paragraphs and layout exceptions on route entry and at
// the end of the first scrollable. Detail routes use a placeholder record ID.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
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
    final container = ProviderContainer();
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
        debugPrintSynchronously('AUD $tag $line');
        if (!line.startsWith('DONE') && line != 'OPEN')
          failures.add('$tag $line');
      }
    }

    FlutterError.onError = (d) {
      log(
        'ERR ' +
            d.exceptionAsString().split('\n').first.takeShort +
            ' ' +
            d
                .toString()
                .split('\n')
                .where((e) => e.contains('.dart:'))
                .take(1)
                .join()
                .split('mobile/')
                .last
                .takeShort,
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
            tag = width.toInt().toString() + lang.code + ' ' + path;
            log('OPEN');
            try {
              if (router.canPop()) {
                router.pop();
                await t.pump(const Duration(milliseconds: 450));
              }
              router.go(path.replaceAll(':id', '1'));
              await t.pump();
              for (int i = 0; i < 3; i++)
                await t.pump(const Duration(milliseconds: 350));
              int count = 0;
              void inspect() {
                for (final e in find.byType(RichText).evaluate()) {
                  final r = e.renderObject;
                  if (r is RenderParagraph && r.hasSize) {
                    count++;
                    if (r.didExceedMaxLines &&
                        r.text.toPlainText().trim().isNotEmpty)
                      log(
                        'CUT ' +
                            r.text
                                .toPlainText()
                                .replaceAll('\n', ' ')
                                .takeShort,
                      );
                  }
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
              log('DONE $count');
            } catch (e) {
              log('FAIL ' + e.toString().takeShort);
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
