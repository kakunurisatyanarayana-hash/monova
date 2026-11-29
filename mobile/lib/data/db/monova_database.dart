import 'package:drift/drift.dart';

part 'monova_database.g.dart';

/// The customer book, stored as relational tables on the phone.
///
/// Design rules (so future features can be added safely):
/// - Every row has a text id (UUID made on the device), so rows can be synced later without clashes.
/// - Money is stored as whole paise (integers), never as decimals.
/// - Dates are stored as ISO text (yyyy-MM-dd), so no timezone shift can move a bill to another day.
/// - Foreign keys link bills, payments and edit history to their customer. Deleting a customer removes its rows.
/// - Every change is recorded in [ActivityEntries], so nothing is lost silently.
/// - Schema changes go through [schemaVersion] and a migration step. Never edit an old version in place.

@DataClassName('CustomerRow')
class Customers extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get phone => text().withDefault(const Constant(''))();
  RealColumn get annualRatePercent => real().withDefault(const Constant(0))();
  TextColumn get interestMethod =>
      text().withDefault(const Constant('perBill'))();
  IntColumn get creditMonths => integer().withDefault(const Constant(1))();
  IntColumn get creditDays => integer().withDefault(const Constant(0))();
  TextColumn get partyType => text().withDefault(const Constant('customer'))();
  BoolColumn get iOwe => boolean().withDefault(const Constant(false))();
  BoolColumn get compound => boolean().withDefault(const Constant(false))();
  TextColumn get noteBase64 => text().withDefault(const Constant(''))();
  TextColumn get noteCaption => text().withDefault(const Constant(''))();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('BillRow')
class Bills extends Table {
  TextColumn get id => text()();
  TextColumn get customerId =>
      text().references(Customers, #id, onDelete: KeyAction.cascade)();
  TextColumn get date => text()();
  TextColumn get billerName => text().withDefault(const Constant(''))();
  TextColumn get description => text().withDefault(const Constant(''))();
  IntColumn get amountCents => integer()();
  IntColumn get finalCents => integer()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('PaymentRow')
class Payments extends Table {
  TextColumn get id => text()();
  TextColumn get customerId =>
      text().references(Customers, #id, onDelete: KeyAction.cascade)();
  TextColumn get billId =>
      text().nullable().references(Bills, #id, onDelete: KeyAction.setNull)();
  TextColumn get date => text()();
  IntColumn get cents => integer()();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column> get primaryKey => {id};
}

/// The reason-and-history for each change to a bill or payment. Kept forever, never edited.
@DataClassName('EditRow')
class Edits extends Table {
  TextColumn get id => text()();
  TextColumn get targetKind => text()(); // 'bill' or 'payment'
  TextColumn get targetId => text()();
  TextColumn get at => text()();
  TextColumn get reason => text()();
  TextColumn get before => text()();
  TextColumn get after => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The activity log: who did what, when, and why. Append-only.
@DataClassName('ActivityRow')
class ActivityEntries extends Table {
  TextColumn get id => text()();
  TextColumn get at => text()();
  TextColumn get who => text()();
  TextColumn get action => text()();
  TextColumn get kind => text()();
  TextColumn get customer => text()();
  TextColumn get label => text()();
  TextColumn get reason => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Changes waiting to be sent to the server. A row is removed (or marked sent) only after the server confirms it.
/// [status]: pending, sent, conflict or rejected. Conflicts and rejections stay until the owner acts on them.
@DataClassName('OutboxRow')
class Outbox extends Table {
  TextColumn get eventId => text()();
  TextColumn get entity => text()(); // customer, bill, payment or edit
  TextColumn get recordId => text()();
  IntColumn get baseVersion => integer().withDefault(const Constant(0))();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  TextColumn get payload => text()(); // the fields, as JSON
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get message => text().withDefault(const Constant(''))();
  TextColumn get createdAt => text()();

  @override
  Set<Column> get primaryKey => {eventId};
}

@DriftDatabase(tables: [Customers, Bills, Payments, Edits, ActivityEntries, Outbox])
class MonovaDatabase extends _$MonovaDatabase {
  MonovaDatabase(super.e);

  /// Version 1: the customer book. Version 2: the outbox for sync. Add a new version and a migration step for every later change.
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.createTable(outbox);
    },
    beforeOpen: (details) async {
      // Enforce foreign keys on every connection.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
