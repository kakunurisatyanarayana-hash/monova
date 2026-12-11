import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:monova_app/state/providers.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/rate_input.dart';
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
      await tester.tap(find.text(tr('fin_loans_add')).first);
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
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text(tr('ledger_pc_interest_label')), findsNothing);
    await tester.ensureVisible(find.text(tr('safe_interest')));
    await tester.tap(find.text(tr('safe_interest')));
    await tester.pumpAndSettle();
    expect(find.text(tr('ledger_pc_interest_label')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
