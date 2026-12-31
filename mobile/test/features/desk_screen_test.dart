import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/operations.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/desk/desk_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final size in [const Size(320, 568), const Size(800, 1024)]) {
    testWidgets('Register and forms at $size', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      final old = currentLang;
      addTearDown(() {
        t.view.reset();
        currentLang = old;
      });
      for (final lang in AppLang.values) {
        currentLang = lang;
        for (final desk in Desk.values) {
          await t.pumpWidget(
            MaterialApp(
              key: UniqueKey(),
              theme: MonovaTheme.build(Brightness.dark),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(1.35)),
                child: Directionality(
                  textDirection: lang == AppLang.ur
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  child: child!,
                ),
              ),
              home: DeskScreen(initial: desk),
            ),
          );
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: '$lang $desk');
          final add = find.text(tr('desk_${firstTasks(desk).first.name}'));
          await t.scrollUntilVisible(
            add,
            135,
            scrollable: find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await t.pumpAndSettle();
          await t.tap(add);
          await t.pumpAndSettle();
          expect(
            find.text(tr('common_save')),
            findsOneWidget,
            reason: '$lang $desk',
          );
          expect(t.takeException(), isNull, reason: '$lang $desk');
        }
      }
    });
  }
}
