import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/farm/farm_hub.dart';

void main() {
  setUp(() {
    AgriStore.testStorage = MemoryAgriStorage();
  });

  testWidgets('the farm opens on the customer list and invites the first customer', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: MonovaTheme.build(Brightness.light), home: const FarmHubScreen()));
    await tester.pumpAndSettle();
    expect(find.text('New customer'), findsOneWidget);
    expect(find.textContaining('Add your first customer'), findsOneWidget);
  });
}
