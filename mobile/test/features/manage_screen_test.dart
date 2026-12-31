import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/farm/manage_screen.dart';

void main() {
  setUp(() {
    AgriStore.testStorage = MemoryAgriStorage();
  });

  testWidgets('the manage screen has a tab for each kind of record and the recycle bin', (tester) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(theme: MonovaTheme.build(Brightness.light), home: const ManageScreen()));
    await tester.pumpAndSettle();
    for (final tab in ['Customers', 'Fields', 'People', 'Groups', 'Recycle bin']) {
      expect(find.text(tab), findsWidgets, reason: 'missing tab: $tab');
    }
    expect(find.text('Nothing saved here yet.'), findsOneWidget);
    await tester.tap(find.text('Recycle bin').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('The recycle bin is empty'), findsOneWidget);
  });
}
