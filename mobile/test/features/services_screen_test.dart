import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/features/services/services_screen.dart';

void main() {
  testWidgets(
    'service search finds tasks and combinations in other languages',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: const ServicesScreen(),
        ),
      );
      for (final (query, key) in [
        ('teacher salary', 'staff_title'),
        ('payslip','staff_title'),
        ('tds','staff_title'),
        ('professional tax','staff_title'),
        (translatedLabel('tax_company',AppLang.te),'staff_title'),
        (translatedLabel('staff_unpaid', AppLang.te), 'staff_title'),
        ('college tuition', 'fee_title_plans'),
        ('move order', 'trade_billing'),
      ]) {
        await tester.enterText(find.byType(TextField), query);
        await tester.pumpAndSettle();
        expect(find.text(tr(key)), findsOneWidget, reason: query);
      }
    },
  );

  testWidgets('school and restaurant search works across languages', (
    tester,
  ) async {
    final original = currentLang;
    addTearDown(() => currentLang = original);
    currentLang = AppLang.te;
    await tester.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.light),
        home: const ServicesScreen(),
      ),
    );
    for (final query in [
      'fees',
      'school fees',
      'students',
      'स्कूल की फीस',
      'school',
    ]) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pump();
      expect(find.text(tr('fee_title_plans')), findsWidgets, reason: query);
    }
    await tester.enterText(find.byType(TextField), 'scan menu');
    await tester.pump();
    expect(find.text(tr('trade_menu')), findsOneWidget);
  });
  for (final language in AppLang.values) {
    testWidgets(
      'owner search in English and Telugu with ${language.name} labels',
      (tester) async {
        final original = currentLang;
        addTearDown(() => currentLang = original);
        currentLang = language;
        await tester.pumpWidget(
          MaterialApp(
            theme: MonovaTheme.build(Brightness.light),
            home: const ServicesScreen(),
          ),
        );
        for (final query in [
          'OWNER',
          translatedLabel('ledger_svc_owner', AppLang.te),
        ]) {
          await tester.enterText(find.byType(TextField), query);
          await tester.pump();
          expect(
            find.widgetWithText(ListTile, tr('ledger_svc_owner')),
            findsOneWidget,
          );
          expect(find.text(tr('nav_backup')), findsNothing);
          expect(tester.takeException(), isNull);
        }
      },
    );
  }

  testWidgets(
    'services fit large text on a small phone and keep search usable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: const ServicesScreen(),
        ),
      );
      await tester.enterText(find.byType(TextField), 'calendar');
      await tester.pump();
      expect(find.text('Hindu calendar'), findsOneWidget);
      final section = allServiceSections.firstWhere(
        (s) => s.items.any((i) => i.route == '/tools/calendar'),
      );
      expect(find.text(section.subtitle!), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
  for (final width in [360.0, 1000.0]) {
    testWidgets('services are visible without opening groups at $width px', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: const ServicesScreen(),
        ),
      );
      expect(find.byType(ExpansionTile), findsNothing);
      expect(find.text('Customers & suppliers'), findsOneWidget);
      final field = find.byType(TextField);
      await tester.enterText(field, 'calendar');
      await tester.pump();
      expect(find.text('Hindu calendar'), findsOneWidget);
      expect(find.text('Customers & suppliers'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
