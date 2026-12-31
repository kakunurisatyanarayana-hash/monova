import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:monova_app/core/fees/fee_plan.dart';
import 'package:monova_app/core/format.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/features/fees/fee_forms.dart';

void main() {
  test('suggested amount gets one optional marker in each language', () {
    for (final language in AppLang.values) {
      final label = translatedLabel('fee_suggested_hint', language);
      final wrapper = translatedLabel('fee_optional_label', language);
      final suffix = wrapper.replaceAll('{label}', '').trim();
      expect(suffix, isNotEmpty);
      expect(label.contains(suffix), isFalse, reason: language.code);
    }
  });

  test(
    'generated terms follow the selected language, manual titles stay intact',
    () {
      final original = currentLang;
      addTearDown(() => currentLang = original);
      currentLang = AppLang.te;
      FeeItem sample(String? schedule) => FeeItem(
        id: 'i',
        studentId: 's',
        title: 'Tuition Term 2, 2026-27',
        amountPaise: 250000,
        dueDate: DateTime(2026, 9),
        period: 'AY2026-T2',
        scheduleId: schedule,
      );
      expect(feeItemLabel(sample('a')), 'Tuition · టర్మ్ 2, 2026-27');
      expect(feeItemLabel(sample(null)), 'Tuition Term 2, 2026-27');
    },
  );

  test('date labels switch language without changing stored dates', () {
    final original = currentLang;
    addTearDown(() => currentLang = original);
    final date = DateTime(2026, 12, 23);
    for (final lang in AppLang.values) {
      currentLang = lang;
      expect(dayLabel(date), isNotEmpty);
      expect(ymd(date), '2026-12-23');
    }
    currentLang = AppLang.te;
    expect(dayLabel(date), isNot(contains('Dec')));
    currentLang = AppLang.en;
    expect(dayLabel(date), '23 Dec 2026');
  });
  testWidgets('over-limit refund stays editable', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showFeeForm(
                ctx,
                title: 'Refund',
                fields: const [
                  FeeField('amount', 'Amount', number: true, maxPaise: 40000),
                ],
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '401');
    await t.tap(find.text(tr('fee_save')));
    await t.pumpAndSettle();
    expect(find.text(tr('trade_limit')), findsOneWidget);
    await t.enterText(find.byType(TextField), '400');
    await t.tap(find.text(tr('fee_save')));
    await t.pumpAndSettle();
    expect(find.text('Refund'), findsNothing);
  });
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
    // A finder alone also passes when the selected text is clipped to one line.
    final paragraph = tester.renderObject<RenderParagraph>(find.text(name));
    expect(paragraph.didExceedMaxLines, isFalse);
    final bounds = tester.getRect(find.byType(InputDecorator).first);
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: name.length),
    );
    expect(boxes.length, greaterThan(1));
    final bottom = paragraph.localToGlobal(Offset(0, boxes.last.bottom)).dy;
    expect(bottom, lessThanOrEqualTo(bounds.bottom));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other').last);
    await tester.pumpAndSettle();
    expect(find.text('Other'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
