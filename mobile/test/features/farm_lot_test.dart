import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_hierarchy.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/farm/farm_lot.dart';

void main() {
  setUp(() {
    AgriStore.testStorage = MemoryAgriStorage();
  });

  testWidgets('tapping a bag opens its weight, and the weight shows on that bag', (tester) async {
    final store = FarmStore(MemoryAgriStorage());
    final lot = newLot(id: 'l1', lotNumber: '1', lotDate: DateTime(2026, 11, 20), bagCount: 4);
    await store.savePeriods([
      CropPeriod(id: 'p1', customerId: 'c1', fieldId: 'f1', crop: 'Paddy', startDate: DateTime(2026, 10, 1), lots: [lot]),
    ]);
    // The screen reads from the same storage the test saved to.
    AgriStore.testStorage = store.storage as AgriStorage?;

    await tester.pumpWidget(MaterialApp(
      theme: MonovaTheme.build(Brightness.light),
      home: const LotScreen(periodId: 'p1', lotId: 'l1'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Bag register'), findsOneWidget);

    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    expect(find.text('Bag 2 weight'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '51.5');
    await tester.tap(find.text('Save bag'));
    await tester.pumpAndSettle();
    expect(find.text('Save bag'), findsNothing, reason: 'dialog should be closed');
    expect(find.text('51.5'), findsOneWidget, reason: 'bag tile should show the weight');
  });
}
