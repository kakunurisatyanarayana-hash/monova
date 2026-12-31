import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/menu.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/record_backup.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/dining/dining_screen.dart';
import 'package:monova_app/features/dining/food_menu_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'priced rows with local digits, review errors and backup round trip',
    () async {
      final d = MenuDraft(
        '1. Idli .... ₹40/-\nదోస ౮౦\nCoffee Rs. 25.50\nMeals 1,250',
      );
      expect(d.errors, isEmpty);
      expect(d.items.values.map((e) => e.price), [4000, 8000, 2550, 125000]);
      final bad = MenuDraft(
        'Starters\nDosa 40 80\nTea 10\nTEA 15\nGST 5\nCoffee -25\nIdli 0',
      );
      expect(bad.errors, [1, 2, 4, 5, 6, 7]);
      await FoodMenuStore.save(d.items.values.toList());
      final saved = await readRecords();
      await FoodMenuStore.save([]);
      await writeRecords(saved);
      expect((await FoodMenuStore.load()).last.price, 125000);
    },
  );
  testWidgets('save menu once and select a saved dish from a new bill', (
    t,
  ) async {
    t.view.physicalSize = const Size(340, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    Future<void> tap(String label) async {
      final f = find.text(label).last;
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await t.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.dark),
        home: const FoodMenuScreen(),
      ),
    );
    await t.pumpAndSettle();
    await tap(tr('trade_add'));
    await t.enterText(
      find.byType(TextFormField).last,
      'Idli 40\nMasala Dosa 85',
    );
    await t.pumpAndSettle();
    await tap('${tr('bd_save')} (2)');
    expect(find.text('Idli'), findsOneWidget);
    await t.pumpWidget(
      MaterialApp(
        key: const ValueKey('bill'),
        theme: MonovaTheme.build(Brightness.light),
        home: const DiningScreen(),
      ),
    );
    await t.pumpAndSettle();
    await tap(tr('trade_new'));
    expect(find.text(tr('trade_manualDish')), findsOneWidget);
    expect(find.text(tr('trade_unit')), findsNothing);
    await tap(tr('trade_manualDish'));
    expect(find.text(tr('trade_unit')), findsOneWidget);
    await tap(tr('trade_manualDish'));
    await tap(tr('trade_menu'));
    await tap('Masala Dosa');
    expect(find.byType(FoodMenuScreen), findsNothing);
    expect(find.textContaining('Masala Dosa · 1 × '), findsOneWidget);
    expect(find.textContaining('Masala Dosa'), findsAtLeastNWidgets(2));
    expect(t.takeException(), isNull);
  });
  testWidgets('menu layout for all languages on a narrow phone', (t) async {
    t.view.physicalSize = const Size(320, 720);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final before = currentLang;
    addTearDown(() => currentLang = before);
    for (final l in AppLang.values) {
      currentLang = l;
      await t.pumpWidget(
        MaterialApp(
          key: ValueKey(l),
          theme: MonovaTheme.build(Brightness.light),
          builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(ctx)
                .copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const FoodMenuScreen(),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text(tr('trade_scanMenu')), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });
}
