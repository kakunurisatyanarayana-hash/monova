import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/farm/quick_entry_screen.dart';

Future<void> _pump(WidgetTester tester) async {
  await tester.pumpWidget(MaterialApp(theme: MonovaTheme.build(Brightness.light), home: const QuickEntryScreen()));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    AgriStore.testStorage = MemoryAgriStorage();
  });

  testWidgets('the harvest entry is one page: every step and the save button are on it', (tester) async {
    await _pump(tester);
    for (final step in ['Customer', 'Field', 'Crop', 'Lot and bags', 'Weigh the bags', 'Price and payment']) {
      expect(find.text(step), findsOneWidget, reason: 'missing step: $step');
    }
    expect(find.text('Save this lot'), findsOneWidget);
    expect(find.textContaining('of 100 weighed'), findsOneWidget);
  });

  testWidgets('the History tab lists saved lots, and says so when there are none', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No lots saved yet'), findsOneWidget);
  });

  testWidgets('tapping a bag opens its weight entry, and a typed weight marks the bag', (tester) async {
    await _pump(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('bag-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('bag-0')));
    await tester.pumpAndSettle();
    expect(find.text('Bag 1 of 100'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '50.5');
    await tester.tap(find.text('Save and next'));
    await tester.pumpAndSettle();
    expect(find.text('Bag 2 of 100'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 of 100 weighed'), findsOneWidget);
  });
}
