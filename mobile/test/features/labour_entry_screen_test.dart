import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/farm/labour_entry_screen.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(theme: MonovaTheme.build(Brightness.light), home: const Scaffold(body: LabourEntryScreen())));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    AgriStore.testStorage = MemoryAgriStorage();
  });

  testWidgets('the daily labour page shows the farm, the day and who came, with the team and settle buttons', (tester) async {
    await _pump(tester);
    for (final step in ['1  Where', '2  Day', '3  Who came today']) {
      expect(find.text(step), findsOneWidget, reason: 'missing step: $step');
    }
    expect(find.text('Team and wages'), findsOneWidget);
    expect(find.text('Settle bills'), findsOneWidget);
    expect(find.text('Type the customer and field first.'), findsOneWidget);
  });

  testWidgets('the History segment shows saved days, and says so when there are none', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No labour days saved yet'), findsOneWidget);
  });
}
