import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/theme_mode.dart';
import 'package:monova_app/features/shell/quick_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('phone and desktop share the saved theme selection', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    Widget app(bool compact) => ProviderScope(
      child: Consumer(
        builder: (context, ref, _) {
          final mode = ref.watch(themeModeProvider);
          return MaterialApp(
            theme: MonovaTheme.build(
              Brightness.light,
              grey: mode == AppThemeMode.grey,
            ),
            darkTheme: MonovaTheme.build(Brightness.dark),
            themeMode: mode.materialMode,
            home: Scaffold(body: ThemeMenuButton(compact: compact)),
          );
        },
      ),
    );
    await tester.pumpWidget(app(true));
    await tester.pumpAndSettle();
    for (final mode in [
      AppThemeMode.dark,
      AppThemeMode.light,
      AppThemeMode.system,
      AppThemeMode.grey,
    ]) {
      await tester.tap(find.byType(ThemeMenuButton));
      await tester.pumpAndSettle();
      for (final option in AppThemeMode.values) {
        expect(find.text(themeLabel(option)), findsOneWidget);
      }
      await tester.tap(find.text(themeLabel(mode)));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(ThemeMenuButton));
      expect(
        ProviderScope.containerOf(
          context,
          listen: false,
        ).read(themeModeProvider),
        mode,
      );
      if (mode == AppThemeMode.grey) expect(context.monova, MonovaColors.grey);
      if (mode == AppThemeMode.dark) expect(context.monova, MonovaColors.dark);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app(false));
    await tester.pumpAndSettle();
    expect(find.text('Grey'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
