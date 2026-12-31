import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/fees/fee_plan.dart';
import 'package:monova_app/core/fees/fee_store.dart';
import 'package:monova_app/core/widgets.dart';
import 'package:monova_app/features/fees/fee_plan_screen.dart';
import 'package:monova_app/features/fees/student_fees_screen.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/entry_store.dart';
import 'package:monova_app/features/entries/quick_add_screen.dart';
import 'package:monova_app/features/property/property_payments.dart';
import 'package:monova_app/features/qr/qr_tools.dart';
import 'package:monova_app/features/qr/qr_common.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  var viewport = const Size(340, 750);
  Future<void> show(WidgetTester t, Widget child) async {
    t.view.physicalSize = viewport;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.light),
        home: child,
        builder: (context, w) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.25)),
          child: w!,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'Quick add refreshes the open list after a type switch and save',
    (t) async {
      await show(t, const QuickAddScreen());
      expect(find.text(tr('ledger_ent_record_spend')), findsNothing);
      await t.tap(find.text(tr('ledger_ent_income')).last);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).first, '450');
      final save = find.text(tr('ledger_ent_save'));
      await t.ensureVisible(save);
      await t.pumpAndSettle();
      await t.tap(save.hitTestable());
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 350));
      await t.pumpAndSettle();
      final e = (await EntryStore.loadEntries()).single;
      expect(e.income, isTrue);
      expect(e.cents, 45000);
      expect(find.textContaining('450.00'), findsWidgets);
    },
  );
  testWidgets('QR preview follows the chosen language and clears on edit', (
    t,
  ) async {
    final old = currentLang;
    currentLang = AppLang.te;
    addTearDown(() => currentLang = old);
    await show(t, const MakeQrScreen());
    await t.enterText(find.byType(TextField).first, 'Lunch bill 450');
    await t.tap(find.text(tr('grp_qr_make_btn')));
    await t.pumpAndSettle();
    expect(t.widget<QrCard>(find.byType(QrCard)).title, tr('grp_qr_k_text'));
    await t.enterText(find.byType(TextField).first, 'Updated');
    await t.pumpAndSettle();
    expect(find.byType(QrCard), findsNothing);
  });
  for (final size in [
    const Size(340, 750),
    if (const bool.fromEnvironment('FULL_LAYOUT')) ...[
      const Size(320, 568),
      const Size(800, 1280),
      const Size(1024, 640),
      const Size(740, 360),
    ],
  ]) {
    for (final lang in AppLang.values) {
      testWidgets(
        'school actions reserve space below student rows and deposits $size $lang',
        (t) async {
          viewport = size;
          final old = currentLang;
          currentLang = lang;
          addTearDown(() {
            currentLang = old;
            viewport = const Size(340, 750);
          });
          const name = 'Sri Lakshmi Venkata Satyanarayana';
          await FeeStore.savePlans([
            const FeePlan(
              id: 'p',
              name: 'Class 5',
              students: [
                FeeStudent(id: 's', name: name, group: '5A', roll: '27'),
              ],
            ),
          ]);
          for (final page in [
            const FeePlanScreen(id: 'p'),
            const StudentFeesScreen(planId: 'p', studentId: 's'),
          ]) {
            await show(t, page);
            final action = find.byType(PageActionBar);
            final list = find.byType(ListView).first;
            expect(
              t.getRect(list).bottom,
              lessThanOrEqualTo(t.getRect(action).top),
            );
            if (page is StudentFeesScreen) {
              final add = find.text(tr('fee_add_fee'));
              await t.ensureVisible(add);
              await t.pumpAndSettle();
              await t.tap(add);
            } else {
              await t.tap(find.text(tr('fee_add_student')));
            }
            await t.pumpAndSettle();
            expect(find.text(tr('fee_save')), findsOneWidget);
            Navigator.of(t.element(find.text(tr('fee_save')))).pop();
            await t.pumpAndSettle();
          }
        },
      );
      testWidgets('Rent payment and expense fields fit in ${lang.code} $size', (
        t,
      ) async {
        viewport = size;
        final old = currentLang;
        currentLang = lang;
        addTearDown(() => currentLang = old);
        for (final expense in [false, true]) {
          await show(
            t,
            Scaffold(
              body: SingleChildScrollView(
                child: PaymentForm(
                  key: UniqueKey(),
                  propertyId: 'p',
                  expenseOnly: expense,
                ),
              ),
            ),
          );
          expect(t.takeException(), isNull);
          if (expense) {
            final picker = t.widget<DropdownButtonFormField<String>>(
              find.byType(DropdownButtonFormField<String>).first,
            );
            expect(picker.initialValue, 'expense');
            await t.tap(find.byType(DropdownButtonFormField<String>).first);
            await t.pumpAndSettle();
            expect(find.text(tr('prop_pay_rent_received')), findsNothing);
          }
        }
      });
    }
  }
}
