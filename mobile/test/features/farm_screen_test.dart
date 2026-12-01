import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/farm/farm_screen.dart';

void main() {
  setUp(() {
    AgriStore.testStorage = MemoryAgriStorage();
  });

  testWidgets('the farm screen opens with crops, workers and jobs, and says what is empty', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: MonovaTheme.build(Brightness.light), home: const FarmScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Crops'), findsOneWidget);
    expect(find.text('Workers'), findsOneWidget);
    expect(find.text('Jobs'), findsOneWidget);
    expect(find.text('No crop lots yet.'), findsOneWidget);
    await tester.tap(find.text('Workers'));
    await tester.pumpAndSettle();
    expect(find.text('No workers yet.'), findsOneWidget);
    expect(find.textContaining('A wage is optional'), findsOneWidget);
  });
}
