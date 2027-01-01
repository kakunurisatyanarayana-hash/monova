import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/staff.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/desk/staff_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'payment confirmation closes only the root sheet and keeps the employee page',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      await StaffStore.save({
        'code': 'B2',
        'name': 'Tutor',
        'job': 'Science',
        'dept': 'Science',
        'base': 3000000,
        'rate': 100000,
      });
      await t.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.dark),
          home: Navigator(
            onGenerateRoute: (_) =>
                MaterialPageRoute<void>(builder: (_) => const StaffScreen()),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).first, 'missing');
      await t.pumpAndSettle();
      expect(find.text(tr('ledger_vault_no_match')), findsOneWidget);
      expect(find.byType(ExpansionTile), findsNothing);
      await t.tap(find.byIcon(Icons.clear));
      await t.pumpAndSettle();
      await t.tap(find.byType(ExpansionTile));
      await t.pumpAndSettle();
      final pay = find.text(tr('ledger_sip_mark_paid'));
      await t.ensureVisible(pay);
      await t.pumpAndSettle();
      await t.tap(pay);
      await t.pumpAndSettle();
      await t.tap(
        find
            .widgetWithText(FilledButton, tr('ledger_sip_mark_paid'))
            .hitTestable(),
      );
      await t.pumpAndSettle();
      expect(find.byType(StaffScreen), findsOneWidget);
      expect(
        PayMonth((await StaffStore.load()).single, DateTime.now()).closed,
        isTrue,
      );
    },
  );
  for (final size in [const Size(320, 568), const Size(800, 1024)]) {
    testWidgets('Staff and pay adjustments at $size', (t) async {
      SharedPreferences.setMockInitialValues({});
      await StaffStore.save({
        'code': 'A1',
        'name': 'Tutor',
        'job': 'Science',
        'dept': 'Science',
        'base': 3000000,
        'rate': 100000,
      });
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      final old = currentLang;
      addTearDown(() {
        t.view.reset();
        currentLang = old;
      });
      for (final lang in AppLang.values) {
        currentLang = lang;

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
            home: const StaffScreen(),
          ),
        );
        await t.pumpAndSettle();
        await t.ensureVisible(find.byType(ExpansionTile));
        await t.pumpAndSettle();
        await t.tap(find.byType(ExpansionTile));
        await t.pumpAndSettle();
        expect(find.text(tr('voice_edit')), findsOneWidget);
        for (final action in [
          tr('tax_company'),
          'TDS · ${DateTime.now().month < 4 ? DateTime.now().year - 1 : DateTime.now().year}',
        ]) {
          final target = find.textContaining(action).first;
          await t.ensureVisible(target);
          await t.pumpAndSettle();
          await t.tap(target);
          await t.pumpAndSettle();
          expect(find.text(tr('fee_save')), findsWidgets);
          expect(t.takeException(), isNull, reason: lang.name);
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
        }
        final law = find.text(tr('pay_law'));
        await t.ensureVisible(law);
        await t.pumpAndSettle();
        await t.tap(law);
        await t.pumpAndSettle();
        expect(find.textContaining('EPF'), findsWidgets);
        expect(t.takeException(), isNull, reason: lang.name);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        final adjust = find.text(tr('staff_adjust'));
        await t.ensureVisible(adjust);
        await t.pumpAndSettle();
        await t.tap(adjust);
        await t.pumpAndSettle();
        expect(
          find.text(
            trf('fee_optional_label', {'label': tr('cvault_kind_note')}),
          ),
          findsOneWidget,
        );
        expect(t.takeException(), isNull, reason: lang.name);
      }
    });
  }
}
