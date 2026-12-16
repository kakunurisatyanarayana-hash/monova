import 'package:monova_app/core/ui/monova_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:monova_app/core/format.dart';
import 'package:monova_app/core/local_store.dart';
import 'package:monova_app/core/loans.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/home/separate_section_card.dart';

void main() {
  testWidgets(
    'empty loans remain visible and refresh independently of card storage',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: Scaffold(
            body: SizedBox(width: 330, child: SeparateSectionCard()),
          ),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.text('Liabilities and cards'), findsOneWidget);
      expect(find.text(money(0)), findsOneWidget);
      final store = await LocalStore.open();
      await store.writeList(loansKey, [
        Loan(
          id: 'sample',
          name: 'Sample',
          kind: 'open',
          principalCents: 75000,
          startDate: DateTime(2026, 1, 1),
        ).toJson(),
      ]);
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.text(money(750)), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      await store.writeList(loansKey, []);
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.text(money(0)), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('narrow credit summary reveals the full label and amount', (
    tester,
  ) async {
    const label = 'Outstanding customer credit';
    const value = '\u20b912,34,56,789.00';
    var opened = false;
    for (final linked in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: Scaffold(
            body: SizedBox(
              width: 110,
              child: MonovaStatTile(
                label: label,
                value: value,
                onTap: linked ? () => opened = true : null,
              ),
            ),
          ),
        ),
      );
      expect(tester.widget<Text>(find.text(label)).maxLines, isNull);
      if (linked) {
        await tester.tap(find.text(label));
        expect(opened, isTrue);
        await tester.longPress(find.text(label));
      } else {
        await tester.tap(find.text(label));
      }
      await tester.pumpAndSettle();
      expect(find.text('$label\n$value'), findsOneWidget);
      Tooltip.dismissAllToolTips();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
