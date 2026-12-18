import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keep the existing Android key alias and file for every reader, including
/// scheduled backups. Use the protected migration path instead of probing
/// current keys through the legacy EncryptedSharedPreferences reader.
/// Never clear a user's encrypted records on a transient keystore error.
const monovaSecureStore = FlutterSecureStorage(
  aOptions: AndroidOptions(
    resetOnError: false,
    migrateOnAlgorithmChange: true,
    migrateWithBackup: true,
  ),
);
