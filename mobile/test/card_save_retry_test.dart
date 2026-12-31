import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/cards/saved_cards_screen.dart';

void main() {
  testWidgets('failed card write retains the draft and permits a retry', (
    tester,
  ) async {
    const store = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    final messenger = tester.binding.defaultBinaryMessenger;
    var writes = 0;
    messenger.setMockMethodCallHandler(store, (call) async {
      if (call.method == 'write' && ++writes == 1) {
        throw PlatformException(code: 'write_failed');
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(store, null));
    tester.view.physicalSize = const Size(700, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.light),
        home: const SavedCardsScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.add_rounded), findsNothing);
    final firstCard = find.text(tr('ledger_card_add_first'));
    expect(firstCard, findsOneWidget);
    await tester.tap(firstCard.hitTestable());
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'DEMO BANK');
    await tester.enterText(fields.at(2), '4111111111111111');
    await tester.enterText(fields.at(3), 'ANITA RAO');
    final save = find.text(tr('ledger_acc_save_card'));
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(writes, 1);
    expect(find.text(tr('ledger_card_saved_fail')), findsOneWidget);
    expect(find.text(tr('ledger_card_saved')), findsNothing);
    expect(find.text('ANITA RAO'), findsOneWidget);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(writes, 2);
    expect(save, findsNothing);
    expect(find.text(tr('ledger_card_saved')), findsOneWidget);
  });
}
