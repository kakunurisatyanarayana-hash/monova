import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/duplicate_review.dart';
import 'package:monova_app/core/entry_store.dart';
import 'package:monova_app/core/fees/fee_plan.dart';
import 'package:monova_app/core/fees/fee_store.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/ledger/duplicate_review_screen.dart';

void main() {
  test('flags repeated activity and payments within an account, leaves the originals untouched', () async {
    final date = DateTime(2026, 8, 2);
    final edit = BillEdit(at: date, reason: 'typo', before: '1', after: '2');
    CreditAccount account(String id, bool supplier) => CreditAccount(
      id: id,
      name: 'Casey',
      phone: '',
      iOwe: supplier,
      annualRatePercent: 0,
      compound: false,
      bills: [
        CreditBill(
          id: id,
          date: date,
          billerName: 'Casey',
          description: 'Rice',
          amountCents: 100,
          finalCents: 100,
          edits: supplier ? [edit] : [edit, edit],
        ),
      ],
      payments: [
        for (final n in supplier ? [1] : [1, 2])
          CreditPayment(id: '$id-$n', date: date, cents: 50, note: ''),
      ],
    );
    final people = [account('a', false), account('b', true)];
    final before = jsonEncode(people);
    final plans = jsonEncode([
      const FeePlan(
        id: 'p',
        name: 'School',
        students: [
          FeeStudent(id: '1', name: 'A', group: '5', section: 'A', roll: '2'),
          FeeStudent(id: '2', name: 'B', group: '5', section: 'B', roll: '2'),
          FeeStudent(id: '3', name: 'C', group: '5', section: 'a', roll: '2'),
        ],
      ),
    ]);
    SharedPreferences.setMockInitialValues({
      FeeStore.storageKey: plans,
      entriesKey: 'invalid',
    });
    final report = await reviewLocalRecords(accounts: () async => people);
    expect(report.first.groups.values.map((g) => g.length), [2, 2]);
    expect(
      report.singleWhere((s) => s.title == 'fee_title_plans').groups,
      hasLength(1),
    );
    expect(report.where((s) => s.failed).single.title, 'money_income_spending');
    expect(jsonEncode(people), before);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(FeeStore.storageKey), plans);
    expect(prefs.getString(entriesKey), 'invalid');
  });

  for (final lang in AppLang.values) {
    testWidgets('review works on a narrow phone in $lang', (t) async {
      final previous = currentLang;
      currentLang = lang;
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(() {
        currentLang = previous;
        t.view.reset();
      });
      final section = ReviewSection('ux_people')
        ..check([1], 'Same record')
        ..check([1], 'Same record');
      await t.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.dark),
          builder: (c, w) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(1.4)),
            child: Directionality(
              textDirection: lang == AppLang.ur
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: w!,
            ),
          ),
          home: DuplicateReviewScreen(scan: () async => [section]),
        ),
      );
      await t.pumpAndSettle();
      await Scrollable.ensureVisible(
        t.element(find.text(tr('ux_people'))),
        alignment: 0.5,
      );
      await t.pumpAndSettle();
      await t.tap(find.text(tr('ux_people')));
      await t.pumpAndSettle();
      expect(find.text('Same record'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
