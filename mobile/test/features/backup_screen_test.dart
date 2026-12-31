import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:monova_app/core/automatic_backup.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/backup/backup_screen.dart';
import 'package:monova_app/features/backup/backup_overview.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'backup failures keep the last successful date and explain recovery',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'monova.backup.schedule': jsonEncode({
          'enabled': true,
          'localFolder': 'content://provider/tree/primary%3ADocuments',
          'localAt': '2026-12-10T10:00:00Z',
          'localError': 'folder',
        }),
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: const BackupScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(tr('auto_access_error')), findsOneWidget);
      expect(find.textContaining('Last backup:'), findsOneWidget);
      expect(find.text(tr('auto_failed')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('damaged settings still allow file recovery and refresh', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    SharedPreferences.setMockInitialValues({
      'monova.backup.schedule': '{broken',
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: MonovaTheme.build(Brightness.light),
        home: const BackupScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(tr('safe_import')), findsOneWidget);
    expect(find.text(tr('auto_retry')), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await tester.tap(find.text(tr('auto_setup')));
    await tester.pumpAndSettle();
    expect(find.text(tr('auto_destinations')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Android setup offers schedule choices and preferred time after choosing a shared folder',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      const folder = MethodChannel('monova/backup_folder');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        folder,
        (call) async =>
            'content://provider/tree/primary%3ADocuments%2FMONOVA%20Backups',
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          folder,
          null,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: const BackupScreen(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('auto_setup')));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.text(tr('auto_choose_folder')));
      await tester.pumpAndSettle();
      expect(find.text('Documents/MONOVA Backups'), findsOneWidget);
      await tester.tap(find.text(tr('setup_continue')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      expect(find.text(tr('ux_backup_hours_mode')), findsOneWidget);
      expect(find.text(tr('auto_weekly')), findsOneWidget);
      await tester.tap(find.text(tr('ux_backup_hours_mode')).last);
      await tester.pumpAndSettle();
      final hours = find.byKey(const ValueKey('backup-hours'));
      expect(hours, findsOneWidget);
      await tester.tap(hours);
      await tester.pumpAndSettle();
      await tester.tap(find.text(backupHoursLabel(3)).last);
      await tester.pumpAndSettle();
      expect(find.text(backupHoursLabel(3)), findsOneWidget);
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('auto_monthly')).last);
      await tester.pumpAndSettle();
      expect(find.text(tr('auto_monthday')), findsOneWidget);
      await tester.tap(find.byIcon(Icons.schedule).last);
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);
      expect((await AutomaticBackup.load()).enabled, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    currentLang = AppLang.en;
  });
  testWidgets(
    'backup page starts compact and explains uninstall only when help is opened',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: const BackupScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(tr('auto_title')), findsOneWidget);
      expect(find.text(tr('safe_recovery')), findsNothing);
      expect(find.text(tr('backup_pass_label')), findsNothing);
      await tester.tap(find.text(tr('auto_reinstall')));
      await tester.pumpAndSettle();
      expect(find.text(tr('safe_recovery')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'one-tap backup asks for a single recovery password on first setup',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: const BackupScreen(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('auto_now')));
      await tester.pumpAndSettle();
      expect(find.text(tr('backup_pass_label')), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text(tr('backup_pass_again')), findsNothing);
      expect((await AutomaticBackup.load()).enabled, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
