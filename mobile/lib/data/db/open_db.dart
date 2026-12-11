import 'package:drift_flutter/drift_flutter.dart';

import 'monova_database.dart';

MonovaDatabase? _db;

/// The one database for the app, opened on first use.
/// Phone: a SQLite file in the app's private storage.
/// Web: SQLite in the browser. The engine files (sqlite3.wasm and drift_worker.js) are in the web folder.
MonovaDatabase openMonovaDatabase() {
  return _db ??= MonovaDatabase(
    driftDatabase(
      name: 'monova',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm?v=3.9.2-mime1'),
        driftWorker: Uri.parse('drift_worker.js?v=2.35.4'),
      ),
    ),
  );
}
