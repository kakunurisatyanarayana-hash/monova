import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/shared/calendar_nav.dart';

void main() {
  testWidgets('date field opens on the given date and returns it on Choose', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);

    DateTime? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                result = await pickDate(
                  context: context,
                  initialDate: DateTime(2026, 12, 5),
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2030, 12, 31),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Day'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('December'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);

    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();

    expect(result, DateTime(2026, 12, 5));
  });

  testWidgets('a start date outside the allowed range is moved inside it', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);

    DateTime? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () async {
              result = await pickDate(
                context: context,
                initialDate: DateTime(1990, 1, 1),
                firstDate: DateTime(2000),
                lastDate: DateTime(2030, 12, 31),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();

    expect(result, DateTime(2000, 1, 1));
  });
}
