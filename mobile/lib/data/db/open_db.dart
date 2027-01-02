import 'package:flutter/foundation.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'monova_database.dart';

import '../../core/record_book.dart';

final _databases = <RecordBook, MonovaDatabase>{};

@visibleForTesting
void setBookDatabasesForTest(Map<RecordBook, MonovaDatabase> databases) {
  _databases
    ..clear()
    ..addAll(databases);
}

/// The one database for the app, opened on first use.
/// Phone: a SQLite file in the app's private storage.
/// Web: SQLite in the browser. The engine files (sqlite3.wasm and drift_worker.js) are in the web folder.
MonovaDatabase openMonovaDatabase([RecordBook book = RecordBook.original]) {
  return _databases[book] ??= MonovaDatabase(
    driftDatabase(
      name: book == RecordBook.original ? 'monova' : 'monova_${book.name}',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm?v=3.9.2-mime1'),
        driftWorker: Uri.parse('drift_worker.js?v=2.35.4'),
      ),
    ),
  );
}
