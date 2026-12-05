import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/shared/calendar_nav.dart';

void main() {
  testWidgets('the month and year picker fits a phone and shows the selected year', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);

    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MonthYearNav(
          month: DateTime.utc(2026, 12, 1),
          onPicked: (_) {},
          onToday: () {},
        ),
      ),
    ));

    await tester.tap(find.text('December 2026'));
    await tester.pumpAndSettle();

    expect(find.text('Year'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Dec'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, '2026'), findsOneWidget);
    expect(errors, isEmpty, reason: errors.map((e) => e.exceptionAsString()).join('\n'));
  });
}
