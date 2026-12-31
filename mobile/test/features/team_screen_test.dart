import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/farm/settle_screen.dart';
import 'package:monova_app/features/farm/team_screen.dart';

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(theme: MonovaTheme.build(Brightness.light), home: page));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    AgriStore.testStorage = MemoryAgriStorage();
  });

  testWidgets('the team screen has three short parts, and a new person added shows with a remove button and no wage box', (tester) async {
    await _pump(tester, const TeamScreen());
    // "Field" is also the label of the field box, so only check that the part is there.
    expect(find.text('Field'), findsWidgets);
    for (final step in ['Team', 'Team leader (mestri)']) {
      expect(find.text(step), findsOneWidget, reason: 'missing part: $step');
    }
    expect(find.text('No one on the team yet.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'New person'), 'Ravi');
    await tester.tap(find.byTooltip('Add person'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove from this field'), findsOneWidget);
    expect(find.text('Usual wage a day ₹'), findsNothing);
  });

  testWidgets('the team page stays at phone width on a wide screen', (tester) async {
    tester.view.physicalSize = const Size(1600, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(theme: MonovaTheme.build(Brightness.light), home: const TeamScreen()));
    await tester.pumpAndSettle();
    final box = tester.getSize(find.widgetWithText(TextField, 'Customer'));
    expect(box.width, lessThanOrEqualTo(560));
  });

  testWidgets('the settle page is empty until a day is saved on the labour page', (tester) async {
    await _pump(tester, const SettleScreen());
    expect(find.textContaining('No labour bills yet'), findsOneWidget);
  });
}
