import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/fees/fee_plan.dart';
import 'package:monova_app/core/fees/fee_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/entry_store.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/voice/record_search.dart';
import 'package:monova_app/features/voice/voice_search_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<List<CreditAccount>> _accounts() async => [];

void main() {
  test('all language search labels work before and after a mixed name', () {
    for (final lang in AppLang.values) {
      final verb = translatedLabel('prop_map_search', lang);
      expect(localSearchQuery('$verb  Ravi 123?'), 'Ravi 123');
      expect(localSearchQuery('Ravi 123 $verb'), 'Ravi 123');
    }
    expect(localSearchQuery('add 100 to Ravi'), isNull);
    expect(matchesLocalRecord('Ravi ఖాతా', 'Ravi Kumar'), isTrue);
    expect(matchesLocalRecord('12', '112'), isFalse);
    expect(matchesLocalRecord('room 12', '112'), isFalse);
  });
  testWidgets('reuse creates a fresh expense only on save', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await EntryStore.saveEntries([
      for (final id in ['old', 'prop-test'])
        MoneyEntry(
          id: id,
          income: false,
          title: 'Bus',
          category: 'Transport',
          cents: 6500,
          date: DateTime(2024),
          notes: 'private',
        ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.light),
        home: const VoiceSearchScreen(loadAccounts: _accounts, query: 'Bus'),
      ),
    );
    await tester.pumpAndSettle();
    final copy = find.byTooltip(tr('trade_reuse'));
    expect(copy, findsOneWidget);
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(find.text('65.00'), findsOneWidget);
    expect(find.text('private'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(await EntryStore.loadEntries(), hasLength(2));
    await tester.tap(copy);
    await tester.pumpAndSettle();
    final save = find.text(tr('ledger_ent_save'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    final entries = await EntryStore.loadEntries();
    expect(entries, hasLength(3));
    final fresh = entries.singleWhere(
      (e) => e.id != 'old' && e.id != 'prop-test',
    );
    expect(fresh.cents, 6500);
    expect(fresh.category, 'Transport');
    expect(fresh.notes, isEmpty);
    expect(DateUtils.isSameDay(fresh.date, DateTime.now()), isTrue);
    expect(entries.firstWhere((e) => e.id == 'old').notes, 'private');
    await tester.enterText(find.byType(TextField).first, 'Missing');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(copy, findsNothing);
  });

  testWidgets('exact roll returns both classes but not a partial roll', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await FeeStore.savePlans([
      for (final name in ['Alpha', 'Beta'])
        FeePlan(
          id: name,
          name: name,
          students: const [
            FeeStudent(id: 'a', name: 'Ravi', roll: '12'),
            FeeStudent(id: 'b', name: 'Ram', roll: '112'),
          ],
        ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.light),
        home: const VoiceSearchScreen(loadAccounts: _accounts, query: '12'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Ravi'), findsNWidgets(2));
    expect(find.textContaining('Ram'), findsNothing);
    expect(find.textContaining('Alpha'), findsOneWidget);
    expect(find.textContaining('Beta'), findsOneWidget);
  });
}
