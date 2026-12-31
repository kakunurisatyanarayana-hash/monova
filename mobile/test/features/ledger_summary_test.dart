import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/ledger/settle_preview.dart';

void main() {
  for (final rate in [0.0, 12.0]) {
    testWidgets(
      'settlement at $rate percent keeps amounts and shows only relevant charges',
      (tester) async {
        currentLang = AppLang.en;
        final day = DateTime(2026, 12, 14);
        final bill = CreditBill(
          id: 'b',
          date: day,
          billerName: 'Test shop',
          description: '',
          amountCents: 10000,
          finalCents: 10000,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: MonovaTheme.build(Brightness.light),
            home: Scaffold(
              body: SettlePreview(
                settleOn: day,
                rate: rate,
                excluded: const [],
                totalCents: 7500,
                breakdowns: [
                  BillBreakdown(
                    bill: bill,
                    daysOpen: 0,
                    openCents: 7500,
                    paidCents: 2500,
                    interestCents: 0,
                    closedOn: null,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('75.00'), findsWidgets);
        expect(find.textContaining('25.00'), findsOneWidget);
        expect(
          find.text(tr('ledger_bill_interest')),
          rate > 0 ? findsOneWidget : findsNothing,
        );
        expect(
          find.textContaining('a year'),
          rate > 0 ? findsWidgets : findsNothing,
        );
        expect(
          find.textContaining('plus their interest'),
          rate > 0 ? findsOneWidget : findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
  test(
    'Material defaults and chip labels use bundled script fonts in both themes',
    () {
      for (final brightness in Brightness.values) {
        final theme = MonovaTheme.build(brightness);
        expect(
          theme.appBarTheme.titleTextStyle!.fontFamilyFallback,
          containsAll(indicFontFallback),
        );
        expect(
          theme.filledButtonTheme.style!.textStyle!
              .resolve({})!
              .fontFamilyFallback,
          containsAll(indicFontFallback),
        );

        expect(
          theme.textTheme.labelMedium!.fontFamilyFallback,
          containsAll(indicFontFallback),
        );
        expect(
          theme.chipTheme.labelStyle!.fontFamilyFallback,
          containsAll(indicFontFallback),
        );
      }
    },
  );
}
