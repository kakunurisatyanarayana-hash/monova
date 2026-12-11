import 'backup_codec.dart';
import 'card_store.dart';
import 'local_store.dart';
import 'record_backup.dart';
import 'vault_store.dart';

Future<BackupContents> readBackupSnapshot() async {
  final store = await LocalStore.open();
  return BackupContents(
    vault: await VaultStore.load(),
    cards: await CardStore.load(),
    loanScenarios: store.readList('monova.loanScenarios', strict: true),
    calcHistory: store.readList('monova.calcHistory', strict: true),
    records: await readRecords(),
    customerBook: await readCustomerBook(),
    farm: await readFarmRecords(),
  );
}
