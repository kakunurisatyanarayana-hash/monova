import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/ui/monova_components.dart';

import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/features/ledger/ledger_screens.dart';

import 'package:monova_app/core/card_store.dart';
import 'package:monova_app/core/calc_ui.dart';
import 'package:monova_app/features/cards/card_visual.dart';

void main() {
  testWidgets('long cardholder names and calculator modes fit at large text', (
    tester,
  ) async {
    const holder = 'SRI VENKATA SATYANARAYANA KUMAR';
    const mode = 'పన్నుతో సహా మొత్తం';
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.dark),
        home: Scaffold(
          body: SizedBox(
            width: 280,
            child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
              child: ListView(
                children: [
                  CalcSwitch<int>(
                    value: selected,
                    options: const [(0, 'Exclusive of GST'), (1, mode)],
                    onChanged: (v) => selected = v,
                  ),
                  CardVisual(
                    card: CardRecord(
                      id: 'demo',
                      bank: 'A very long example bank name',
                      network: 'Mastercard',
                      last4: '1234',
                      holder: holder,
                      expiryMonth: 12,
                      expiryYear: 2030,
                      updatedAt: DateTime(2026),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text(mode));
    expect(selected, 1);
    expect(tester.widget<Text>(find.text(holder)).maxLines, isNull);
    expect(tester.takeException(), isNull);
  });
  for (final language in [AppLang.en, AppLang.te, AppLang.hi]) {
    testWidgets('ledger search, status and required name in $language', (
      tester,
    ) async {
      final previous = currentLang;
      currentLang = language;
      addTearDown(() => currentLang = previous);
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.4)),
            child: child!,
          ),
          home: LedgerScreen(
            loadAccounts: () async => [
              for (final id in ['1', '2', '3', '4'])
                CreditAccount(
                  id: id,
                  name: 'Sri Lakshmi General Stores $id',
                  phone: '',
                  annualRatePercent: 0,
                  compound: false,
                  bills: const [],
                  payments: const [],
                  iOwe: false,
                ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'absent');
      await tester.pumpAndSettle();
      expect(find.text(tr('ledger_vault_no_match')), findsOneWidget);
      await tester.tap(find.byIcon(Icons.clear_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('Sri Lakshmi General Stores 1'), findsOneWidget);
      await tester.tap(find.text(tr('ledger_led_settled')).last);
      await tester.pumpAndSettle();
      expect(find.text(tr('ledger_vault_no_match')), findsOneWidget);
      await tester.tap(find.text(tr('ledger_led_add_person')));
      await tester.pumpAndSettle();
      final save = find.text(tr('ledger_led_save_person'));
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text(tr('ledger_led_err_name')), findsOneWidget);
    });
  }

  for (final width in [320.0, 390.0, 760.0]) {
    testWidgets('full account details and actions at $width', (tester) async {
      const name = 'శ్రీ లక్ష్మీ వెంకటేశ్వర కిరాణా స్టోర్స్';
      const subtitle = 'Customer · Overdue · Interest ₹12,345.00';
      const action = 'లావాదేవీల చరిత్ర';
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: Scaffold(
            body: SizedBox(
              width: width,
              child: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 800),
                  textScaler: TextScaler.linear(1.6),
                ),
                child: ListView(
                  children: [
                    MonovaActionRow(
                      primary: MonovaAction(
                        label: 'Add customer or supplier',
                        onPressed: () {},
                      ),
                      secondary: [
                        MonovaAction(
                          label: action,
                          onPressed: () => opened = true,
                        ),
                      ],
                    ),
                    const MonovaRecordRow(
                      letter: 'శ్రీ',
                      title: name,
                      subtitle: subtitle,
                      amount: '₹12,34,56,789.00',
                      trailing: Icon(Icons.more_vert),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      for (final label in [name, subtitle, action]) {
        final text = tester.widget<Text>(find.text(label));
        expect(text.overflow, isNot(TextOverflow.ellipsis));
        expect(text.maxLines, isNull);
      }
      await tester.tap(find.text(action));
      expect(opened, isTrue);
    });
  }
}
