import 'package:drift_flutter/drift_flutter.dart';

import 'monova_database.dart';

MonovaDatabase? _db;

/// The one database for the phone, opened on first use. The file is kept in the app's private storage.
/// Not used on the web build (the web keeps its current storage until its database files are added).
MonovaDatabase openMonovaDatabase() {
  return _db ??= MonovaDatabase(driftDatabase(name: 'monova'));
}
