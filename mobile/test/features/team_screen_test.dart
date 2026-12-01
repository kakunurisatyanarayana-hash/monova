import 'package:flutter/material.dart';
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

  testWidgets('the team screen has the five parts, and a new person added shows with a usual wage box and a remove button', (tester) async {
    await _pump(tester, const TeamScreen());
    for (final step in ['1  Where', '2  People on the team', '3  Add people', '4  Team leader (mestri) and commission', '5  Groups']) {
      expect(find.text(step), findsOneWidget, reason: 'missing part: $step');
    }
    expect(find.text('No one on the team yet. Add people below.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Ravi');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove from this field'), findsOneWidget);
    expect(find.text('Usual wage for a full day ₹'), findsOneWidget);
  });

  testWidgets('the settle page is empty until a day is saved on the labour page', (tester) async {
    await _pump(tester, const SettleScreen());
    expect(find.textContaining('No labour bills yet'), findsOneWidget);
  });
}
