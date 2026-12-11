import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/widgets.dart';
import 'package:monova_app/features/ledger/credit_bill_entry_form.dart';

void main() {
  setUp(() => currentLang = AppLang.en);
  testWidgets('a shop can save credit with only an amount and no interest', (
    tester,
  ) async {
    CreditBill? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.light),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                saved = await FormSheet.show<CreditBill>(
                  context,
                  title: 'Credit',
                  child: const CreditBillEntryForm(
                    defaultBiller: 'Demo customer',
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text(tr('ledger_led_purchase_interest')), findsNothing);
    expect(find.text(tr('ledger_led_amount_gross')), findsNothing);
    expect(find.text(tr('ledger_led_scan_btn')), findsNothing);
    expect(find.text(tr('simple_item')), findsOneWidget);
    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    expect(fields.first.decoration?.labelText, tr('simple_amount'));
    expect(
      fields.any(
        (field) => (field.decoration?.hintText ?? '').toLowerCase().contains(
          'pesticide',
        ),
      ),
      isFalse,
    );
    await tester.enterText(
      find.byKey(const ValueKey('credit-amount')),
      '125.50',
    );
    await tester.ensureVisible(find.text(tr('simple_save_credit')));
    await tester.tap(find.text(tr('simple_save_credit')));
    await tester.pumpAndSettle();
    expect(saved?.finalCents, 12550);
    expect(saved?.amountCents, 12550);
    expect(saved?.description, isEmpty);
    expect(saved?.billerName, 'Demo customer');
    expect(tester.takeException(), isNull);
  });
}
