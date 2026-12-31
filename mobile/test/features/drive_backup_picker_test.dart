import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/backup/backup_overview.dart';

void main() {
  testWidgets(
    'choosing a Drive backup returns the file without popping the nested page',
    (tester) async {
      final root = GlobalKey<NavigatorState>();
      final nested = GlobalKey<NavigatorState>();
      Map<String, dynamic>? chosen;
      final file = <String, dynamic>{
        'id': 'daily-backup',
        'name': 'Daily.monova',
      };
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: root,
          theme: MonovaTheme.build(Brightness.light),
          home: Scaffold(
            body: Navigator(
              key: nested,
              onGenerateRoute: (_) => MaterialPageRoute(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () async {
                      chosen = await chooseDriveBackup(context, [file]);
                    },
                    child: const Text('Open Drive backups'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Drive backups'));
      await tester.pumpAndSettle();
      expect(root.currentState!.canPop(), isTrue);
      await tester.tap(find.text('Daily.monova'));
      await tester.pumpAndSettle();
      expect(chosen, equals(file));
      expect(root.currentState!.canPop(), isFalse);
      expect(nested.currentState!.canPop(), isFalse);
      expect(find.text('Open Drive backups'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
