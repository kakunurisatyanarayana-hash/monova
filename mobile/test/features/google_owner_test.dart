import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/cloud/owner_account_screen.dart';

void main() {
  for (final lang in AppLang.values) {
    testWidgets('Google owner button fits and disables in ${lang.name}', (
      tester,
    ) async {
      final original = currentLang;
      addTearDown(() => currentLang = original);
      currentLang = lang;
      var taps = 0;
      Future<void> render(bool enabled) => tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.dark),
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
              child: SizedBox(
                width: 276,
                child: OwnerGoogleButton(
                  onPressed: enabled ? () => taps++ : null,
                ),
              ),
            ),
          ),
        ),
      );
      await render(true);
      await tester.pumpAndSettle();
      final button = find.text(tr('owner_continue_google'));
      expect(button, findsOneWidget);
      expect(tr('owner_continue_google'), contains('Google'));
      await tester.tap(button);
      await render(false);
      await tester.tap(button);
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
