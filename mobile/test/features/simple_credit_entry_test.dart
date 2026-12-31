import 'package:monova_app/core/widgets.dart' show PageActionBar;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:monova_app/state/providers.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/rate_input.dart';
import 'package:monova_app/core/rate_units.dart';
import 'package:monova_app/core/rate_presets.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/credit/personal_credit_screen.dart';
import 'package:monova_app/features/loans/loans_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    currentLang = AppLang.en;
  });

  testWidgets(
    'borrowings start without installments and installments do not require interest',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: const LoanTrackerScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PageActionBar), findsNothing);
      final firstLoan = find.text(tr('fin_loans_add_first'));
      expect(firstLoan, findsOneWidget);
      await tester.tap(firstLoan);
      await tester.pumpAndSettle();
      expect(find.byType(RateInput), findsNothing);
      expect(find.text(tr('fin_loans_months_req')), findsNothing);
      await tester.tap(find.text(tr('fin_loans_kind_emi')).first);
      await tester.pumpAndSettle();
      expect(find.text(tr('fin_loans_months_req')), findsOneWidget);
      expect(find.byType(RateInput), findsNothing);
      await tester.tap(find.text(tr('safe_interest')));
      await tester.pumpAndSettle();
      expect(find.byType(RateInput), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('personal credit hides interest entry until enabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [accountsProvider.overrideWith((ref) async => [])],
        child: MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: const PersonalCreditScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PageActionBar));
    await tester.pumpAndSettle();
    expect(find.byType(RatePresets), findsNothing);
    await tester.ensureVisible(find.text(tr('safe_interest')));
    await tester.tap(find.text(tr('safe_interest')));
    await tester.pumpAndSettle();
    expect(find.byType(RatePresets), findsOneWidget);
    expect(find.text(tr('fin_interest_year')), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  for (final lang in AppLang.values) {
    testWidgets('localized rate picker in ${lang.code}', (t) async {
      final old = currentLang;
      currentLang = lang;
      final field = TextEditingController(text: '12');
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 560);
      addTearDown(() {
        currentLang = old;
        t.view.resetPhysicalSize();
        t.view.resetDevicePixelRatio();
        field.dispose();
      });
      await t.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.dark),
          builder: (c, w) => MediaQuery(
            data: MediaQuery.of(c)
                .copyWith(textScaler: TextScaler.linear(1.35)),
            child: w!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  RatePresets(controller: field),
                  RateInput(
                    controller: field,
                    unit: RateUnit.percentYear,
                    onUnitChanged: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('No interest'), findsNothing);
      await t.tap(find.byIcon(Icons.tune_rounded));
      await t.pumpAndSettle();
      final apply = find.text(tr('farm_apply'));
      await t.ensureVisible(apply);
      await t.pumpAndSettle();
      await t.tap(apply);
      await t.pumpAndSettle();
      expect(field.text, '12');
      expect(apply, findsNothing);
    });
  }
}
