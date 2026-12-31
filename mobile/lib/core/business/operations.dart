import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../local_store.dart';

const operationsKey = 'monova.operations.v1';

enum Desk { stock, fees, tables, rooms }

enum Task {
  receive,
  sell,
  customerReturn,
  vendorReturn,
  charge,
  collect,
  refund,
  order,
  serve,
  checkout,
  reserve,
  arrive,
  depart,
  cancel,
  count,
}

enum Pay { none, cash, upi, card }

typedef RowData = Map<String, dynamic>;

String resourceKey(String label) => base64Url
    .encode(
      utf8.encode(label.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ')),
    )
    .replaceAll('=', '');
int? readPaise(String value) {
  final parts = value.trim().split('.');
  if (!RegExp(r'^\d{1,8}(?:\.\d{1,2})?$').hasMatch(value.trim())) return null;
  return int.parse(parts.first) * 100 +
      (parts.length == 2 ? int.parse(parts.last.padRight(2, '0')) : 0);
}

class DeskEvent {
  DeskEvent(this.data);
  final RowData data;
  String get label => data['label'];
  String get key => data['key'];
  String get id => data['id'];
  Desk get desk => Desk.values.byName(data['desk']);
  Task get task => Task.values.byName(data['task']);
  int get balance => data['balance'];
  int get units => data['units'];
  int get paid => data['paid'];
  int get amount => data['amount'];
  int get delta => data['delta'];
  int get rev => data['rev'];
  String get note => data['note'];
  String get actor => data['actor'];
  Pay get pay => Pay.values.byName(data['pay']);
  String get state => data['state'];
  DateTime get time => data['originalAt'] is int
      ? DateTime.fromMillisecondsSinceEpoch(data['originalAt'])
      : data['at'] is Timestamp
      ? (data['at'] as Timestamp).toDate().toLocal()
      : DateTime.fromMillisecondsSinceEpoch(data['at']);
  List<Task> get next => switch (desk) {
    Desk.stock => [
      Task.receive,
      if (balance > 0) ...[Task.sell, Task.vendorReturn],
      if (paid > 0) Task.customerReturn,
    ],
    Desk.fees => [
      Task.charge,
      if (balance > 0) Task.collect,
      if (paid > 0) Task.refund,
    ],
    Desk.tables =>
      state == 'free'
          ? [Task.order]
          : [
              Task.order,
              if (state == 'open') Task.serve,
              Task.checkout,
              Task.cancel,
            ],
    Desk.rooms => switch (state) {
      'reserved' => [Task.arrive, Task.cancel],
      'occupied' => [Task.depart],
      _ => [Task.reserve, Task.arrive],
    },
  };
}

List<Task> firstTasks(Desk d) => switch (d) {
  Desk.stock => [Task.receive],
  Desk.fees => [Task.charge],
  Desk.tables => [Task.order],
  Desk.rooms => [Task.reserve, Task.arrive],
};
bool needsPayment(Task t) => const {
  Task.sell,
  Task.customerReturn,
  Task.vendorReturn,
  Task.receive,
  Task.collect,
  Task.refund,
  Task.checkout,
  Task.depart,
}.contains(t);

/// Whole units for stock, integer paise for balances and signed cash flows.
/// Each new event includes the state after the action and links to its predecessor.
DeskEvent change({
  required Desk desk,
  required String label,
  required Task task,
  required String id,
  required String actor,
  required DateTime now,
  DeskEvent? previous,
  int units = 0,
  int amount = 0,
  Pay pay = Pay.none,
  String note = '',
}) {
  final key = resourceKey(label);
  final counting = task == Task.count;
  if (label.trim().isEmpty ||
      label.trim().length > 100 ||
      note.length > 300 ||
      id.isEmpty ||
      actor.isEmpty ||
      amount < 0 ||
      amount > 9999999999 ||
      units < 0 ||
      units > 999999 ||
      (previous != null && (previous.key != key || previous.desk != desk)) ||
      (!counting && !(previous?.next ?? firstTasks(desk)).contains(task))) {
    throw StateError('invalid');
  }
  var balance = previous?.balance ?? 0;
  var paid = previous?.paid ?? 0;
  var state = previous?.state ?? 'free';
  var delta = 0;
  if (counting) {
    if (previous != null || pay != Pay.cash || units != 0) {
      throw StateError('invalid');
    }
    state = 'count';
  } else {
    if ((desk == Desk.stock) != (units > 0) ||
        needsPayment(task) != (pay != Pay.none)) {
      throw StateError('invalid');
    }
    if ((task == Task.cancel ||
            task == Task.refund ||
            task == Task.order ||
            task == Task.reserve ||
            task == Task.arrive) &&
        note.trim().isEmpty) {
      throw StateError('note');
    }
    if ((task == Task.serve ||
            task == Task.cancel ||
            task == Task.reserve ||
            task == Task.arrive)
        ? amount != 0
        : amount <= 0) {
      throw StateError('amount');
    }
    switch (task) {
      case Task.receive:
        balance += units;
        delta = -amount;
      case Task.sell:
        balance -= units;
        paid += units;
        delta = amount;
      case Task.customerReturn:
        balance += units;
        paid -= units;
        delta = -amount;
      case Task.vendorReturn:
        balance -= units;
        delta = amount;
      case Task.charge:
        balance += amount;
      case Task.collect:
        balance -= amount;
        paid += amount;
        delta = amount;
      case Task.refund:
        balance += amount;
        paid -= amount;
        delta = -amount;
      case Task.order:
        balance += amount;
        state = 'open';
      case Task.serve:
        state = 'served';
      case Task.checkout:
        if (amount != balance) throw StateError('amount');
        delta = balance;
        balance = 0;
        state = 'free';
      case Task.reserve:
        state = 'reserved';
      case Task.arrive:
        state = 'occupied';
      case Task.depart:
        delta = amount;
        state = 'free';
      case Task.cancel:
        state = 'free';
        balance = 0;
      case Task.count:
        throw StateError('invalid');
    }
  }
  if (balance < 0 || paid < 0 || balance > 9999999999 || paid > 9999999999) {
    throw StateError('limit');
  }
  return DeskEvent({
    'id': id,
    'desk': desk.name,
    'label': previous?.label ?? label.trim(),
    'key': key,
    'actor': actor,
    'at': now.millisecondsSinceEpoch,
    'task': task.name,
    'units': units,
    'amount': amount,
    'pay': pay.name,
    'note': note.trim(),
    'state': state,
    'balance': balance,
    'paid': paid,
    'delta': delta,
    'rev': (previous?.rev ?? 0) + 1,
    'prior': previous?.id ?? '',
  });
}

class DeskBook {
  DeskBook(List<DeskEvent> records) {
    for (final e in records) {
      if (e.task != Task.count && e.rev > (heads[e.key]?.rev ?? 0)) {
        heads[e.key] = e;
      }
      events.add(e);
    }
    events.sort((a, b) => b.time.compareTo(a.time));
  }
  final heads = <String, DeskEvent>{};
  final events = <DeskEvent>[];
  Iterable<DeskEvent> day(DateTime date) => events.where(
    (e) =>
        e.time.year == date.year &&
        e.time.month == date.month &&
        e.time.day == date.day,
  );
  int total(DateTime date, Pay method) =>
      day(date)
          .where((e) => e.pay == method)
          .fold<int>(0, (v, e) => v + e.delta);
}

class DeskStore {
  DeskStore(this.desk, {this.owner});
  FirebaseFirestore get db => FirebaseFirestore.instance;
  final Desk desk;
  final String? owner;
  bool get shared => owner != null;
  static bool _writing = false;
  DocumentReference<RowData> get org =>
      db.collection('businessDesks').doc(owner!);
  CollectionReference<RowData> get _base => org.collection(desk.name);
  String get actor =>
      shared ? FirebaseAuth.instance.currentUser!.uid : 'device';
  Future<DeskBook> local() async {
    final store = await LocalStore.open();
    return DeskBook(
      store
          .readList(operationsKey, strict: true)
          .where((e) => e['desk'] == desk.name)
          .map(DeskEvent.new)
          .toList(),
    );
  }

  Stream<DeskBook> watch() {
    if (!shared) return local().asStream();
    return _base
        .doc('log')
        .collection('events')
        .snapshots(includeMetadataChanges: true)
        .where((s) => !s.metadata.isFromCache && !s.metadata.hasPendingWrites)
        .map((s) => DeskBook(s.docs.map((d) => DeskEvent(d.data())).toList()));
  }

  Future<void> save(DeskEvent e) async {
    if (e.desk != desk || e.actor != actor) throw StateError('invalid');
    if (!shared) {
      if (_writing) throw StateError('busy');
      _writing = true;
      try {
        final store = await LocalStore.open();
        final rows = store.readList(operationsKey, strict: true);
        final prior = DeskBook(
          rows.where((r) => r['desk'] == desk.name).map(DeskEvent.new).toList(),
        ).heads[e.key];
        if (rows.any((r) => r['id'] == e.id) ||
            (prior?.id ?? '') != e.data['prior']) {
          throw StateError('stale');
        }
        await store.writeList(operationsKey, [...rows, e.data]);
      } finally {
        _writing = false;
      }
      return;
    }
    final head = _base.doc('current').collection('items').doc(e.key);
    final event = _base.doc('log').collection('events').doc(e.id);
    await db.runTransaction((tx) async {
      final current = (await tx.get(head)).data();
      if ((current?['id'] ?? '') != e.data['prior']) throw StateError('stale');
      final data = {...e.data, 'at': FieldValue.serverTimestamp()};
      tx.set(head, data);
      tx.set(event, data);
    });
  }
}
