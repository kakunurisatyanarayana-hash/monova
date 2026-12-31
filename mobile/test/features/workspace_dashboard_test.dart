import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/format.dart';
import 'package:monova_app/core/workspace.dart';
import 'package:monova_app/features/home/workspace_dashboard.dart';
import 'package:shared_preferences/shared_preferences.dart';

CreditAccount account(String name, bool supplier, int cents) => CreditAccount(
  id: name,
  name: name,
  phone: '',
  annualRatePercent: 0,
  compound: false,
  iOwe: supplier,
  payments: const [],
  bills: [
    CreditBill(
      id: name,
      date: DateTime.now(),
      billerName: name,
      description: 'items',
      amountCents: cents,
      finalCents: cents,
    ),
  ],
);

void main() {
  testWidgets('switch workspace while loading, then open a new expense', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 650);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final pending = Completer<List<CreditAccount>>();
    Future<List<CreditAccount>> load() async => [
      account('Buyer', false, 12500),
      account('Supplier', true, 4500),
    ];
    Widget screen(Workspace role) => MaterialApp(
      theme: MonovaTheme.build(Brightness.light),
      home: Scaffold(
        body: WorkspaceDashboard(
          role: role,
          loadAccounts: role == Workspace.commercial
              ? () => pending.future
              : load,
        ),
      ),
    );
    await tester.pumpWidget(screen(Workspace.commercial));
    await tester.pumpWidget(screen(Workspace.vendor));
    await tester.pumpAndSettle();
    pending.complete([]);
    await tester.pumpAndSettle();
    expect(find.text(money(125)), findsOneWidget);
    expect(find.text(money(45)), findsOneWidget);
    final spend = find.text(tr('shell_record_spending'));
    await tester.ensureVisible(spend);
    await tester.pumpAndSettle();
    await tester.tap(spend);
    await tester.pumpAndSettle();
    expect(find.text(tr('ledger_ent_add_title')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.pumpWidget(screen(Workspace.hostel));
    await tester.pumpAndSettle();
    expect(find.text(tr('home_beds_free')), findsOneWidget);
    expect(find.text(money(125)), findsNothing);
  });
}
