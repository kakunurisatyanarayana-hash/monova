import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/widgets.dart';
import 'package:monova_app/shared/date_inputs.dart';

void main() {
  testWidgets(
    'shared forms open above a nested navigation bar with Save accessible',
    (tester) async {
      final root = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: root,
          theme: MonovaTheme.build(Brightness.light),
          home: Scaffold(
            bottomNavigationBar: const SizedBox(
              height: 82,
              child: Text('Navigation'),
            ),
            body: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => FormSheet.show<void>(
                      context,
                      title: 'Form',
                      child: FilledButton(
                        onPressed: () =>
                            Navigator.of(context, rootNavigator: true).pop(),
                        child: const Text('Save record'),
                      ),
                    ),
                    child: const Text('Open form'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open form'));
      await tester.pumpAndSettle();
      expect(root.currentState!.canPop(), isTrue);
      await tester.tap(find.text('Save record'));
      await tester.pumpAndSettle();
      expect(find.text('Save record'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'compact date follows parent changes instead of stale day/month/year controls',
    (tester) async {
      var date = DateTime(2026, 12, 14);
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return DateSelector(
                  label: 'Date',
                  value: date,
                  onChanged: (value) => setState(() => date = value),
                );
              },
            ),
          ),
        ),
      );
      expect(find.byType(DropdownButtonFormField<int>), findsNothing);
      update(() => date = DateTime(2027, 1, 2));
      await tester.pump();
      expect(find.textContaining('Jan'), findsOneWidget);
      await tester.tap(find.byType(DateSelector));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(date, DateTime(2027, 1, 2));
      expect(tester.takeException(), isNull);
    },
  );
}
