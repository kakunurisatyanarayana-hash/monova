import 'package:flutter/material.dart';
import 'package:monova_app/core/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/features/fees/fee_forms.dart';

void main() {
  test('rupees are converted to paise', () {
    expect(rupeesToPaise('12.5'), 1250);
    expect(rupeesToPaise('1,200'), 120000);
    expect(rupeesToPaise(' 300 '), 30000);
  });

  test('zero, negative and non-numeric amounts are refused', () {
    for (final invalid in ['NaN', 'Infinity', '0.001', '1e100']) {
      expect(rupeesToPaise(invalid), isNull);
    }
    expect(rupeesToPaise('0'), isNull);
    expect(rupeesToPaise('-5'), isNull);
    expect(rupeesToPaise('abc'), isNull);
    expect(rupeesToPaise(''), isNull);
  });

  test('dates are written as yyyy-mm-dd', () {
    expect(ymd(DateTime(2026, 1, 5)), '2026-01-05');
  });

  testWidgets('fee picker shows a long name on a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const name =
        'Class 5 morning batch with transport and after school activities';
    await tester.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showFeeForm(
                context,
                title: 'Choose schedule',
                fields: const [
                  FeeField(
                    'plan',
                    'Schedule',
                    choices: {'a': name, 'b': 'Other'},
                  ),
                ],
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text(name), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other').last);
    await tester.pumpAndSettle();
    expect(find.text('Other'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
