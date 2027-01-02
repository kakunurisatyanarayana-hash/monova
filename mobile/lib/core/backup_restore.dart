import 'package:flutter/foundation.dart';

import 'backup_codec.dart';
import 'record_book.dart';
import 'backup_snapshot.dart';
import 'backup_run_lock.dart';
import 'card_store.dart';
import 'local_store.dart';
import 'record_backup.dart';
import 'vault_store.dart';

/// Restoration continues across a page rebuild and reports partial storage failures truthfully.
class BackupRestore {
  static final busy = ValueNotifier(false);
  static Future<MergeResult> run(String text, String password) async {
    if (busy.value) {
      throw const BackupException('A restore is already running.');
    }
    busy.value = true;
    try {
      return await withBackupLock(() => _run(text, password));
    } finally {
      busy.value = false;
    }
  }

  static Future<MergeResult> _run(String text, String password) async {
    var started = false;
    try {
      final incoming = await BackupCodec.decrypt(text, password);
      final current = await readBackupSnapshot();
      final result = mergeBackups(current, incoming);
      if (kIsWeb) {
        await checkBrowserSpace(restoreGrowthChars(current, result.merged));
      }
      final store = await LocalStore.open();
      started = true;
      await VaultStore.save(result.merged.vault);
      await store.writeList(
        'monova.loanScenarios',
        result.merged.loanScenarios,
      );
      await store.writeList('monova.calcHistory', result.merged.calcHistory);
      await CardStore.save(result.merged.cards);
      await writeRecords(result.merged.records);
      await writeCustomerBook(result.merged.customerBook);
      for (final book in RecordBook.separate) {
        final customers = result.merged.records[book.customersKey];
        if (customers != null && customers.isNotEmpty) {
          await writeCustomerBook(customers, book);
        }
      }
      await writeFarmRecords(result.merged.farm);
      return result;
    } on BackupException {
      rethrow;
    } catch (_) {
      throw BackupException(
        started
            ? 'Restore could not finish. Some records may have been added. Keep the backup and try again.'
            : 'The backup could not be restored. Nothing was changed.',
      );
    }
  }
}
