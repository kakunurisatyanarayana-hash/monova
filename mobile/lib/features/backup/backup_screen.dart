import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/automatic_backup.dart';
import '../../core/backup_codec.dart';
import '../../core/backup_restore.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import 'backup_overview.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;
  int _revision = 0;

  Future<void> _export() async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (!await AutomaticBackup.hasPassword()) {
        if (!mounted) return;
        final password = await requestRecoveryPassword(context);
        if (password == null) return;
        await AutomaticBackup.rememberPassword(password);
      }
      if (!mounted) return;
      setState(() => _busy = true);
      final text = await AutomaticBackup.encryptedSnapshot();
      final path = await FilePicker.saveFile(
        fileName:
            'MONOVA-${DateTime.now().toUtc().toIso8601String().replaceAll(':', '-')}.monova',
        bytes: Uint8List.fromList(utf8.encode(text)),
      );
      if (kIsWeb || path != null) {
        await AutomaticBackup.recordFileExport(confirmed: !kIsWeb);
      }
      if (mounted) setState(() => _revision++);
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(tr('backup_create_failed'))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openFile() async {
    if (_busy || BackupRestore.busy.value) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final files = await FilePicker.pickFiles(withData: true);
      if (files == null) return;
      final bytes = files.files.single.bytes;
      if (bytes == null) throw const FormatException();
      await _restore(utf8.decode(bytes));
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(tr('backup_restore_failed'))),
      );
    }
  }

  Future<void> _restore(String text) async {
    if (!mounted || BackupRestore.busy.value) return;
    final messenger = ScaffoldMessenger.of(context);
    if (!text.trim().startsWith('MONOVA-BACKUP-1:')) {
      messenger.showSnackBar(
        SnackBar(content: Text(tr('backup_restore_failed'))),
      );
      return;
    }
    final password = await requestRecoveryPassword(context, restoring: true);
    if (password == null) return;
    try {
      final result = await BackupRestore.run(text, password);
      if (!await AutomaticBackup.hasPassword()) {
        await AutomaticBackup.rememberPassword(password);
      }
      final count =
          result.recordsAdded +
          result.customersAdded +
          result.vaultAdded +
          result.cardsAdded +
          result.scenariosAdded +
          result.historyAdded;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            count == 0
                ? tr('backup_nothing_new')
                : trf('auto_restored_count', {'count': count}),
          ),
        ),
      );
    } on BackupException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(tr('backup_restore_failed'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: MonovaPageTitle(tr('nav_backup'))),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ValueListenableBuilder<bool>(
          valueListenable: BackupRestore.busy,
          builder: (context, restoring, _) => Column(
            children: [
              if (_busy || restoring) const LinearProgressIndicator(),
              Expanded(
                child: AbsorbPointer(
                  absorbing: _busy || restoring,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                    children: [
                      BackupOverview(
                        key: ValueKey(_revision),
                        onExport: _export,
                        onRestoreFile: _openFile,
                        onRestoreText: _restore,
                      ),
                      const SizedBox(height: 12),
                      ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(horizontal: 8),
                        title: Text(tr('auto_reinstall')),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              tr('safe_recovery'),
                              style: TextStyle(
                                color: context.monova.muted,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
