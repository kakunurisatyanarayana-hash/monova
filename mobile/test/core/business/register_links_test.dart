import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/business/operations.dart';
import 'package:monova_app/core/business/register_links.dart';
import 'package:monova_app/core/entry_store.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/i18n_business.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'retry a lost response once and stop immediately on revoked access',
    () async {
      var n = 0;
      final result = await retryRegisterLink(() async {
        if (++n == 1) {
          throw FirebaseException(
            plugin: 'cloud_firestore',
            code: 'deadline-exceeded',
          );
        }
        return false;
      });
      expect(result, isFalse);
      expect(n, 2);
      for (final code in ['permission-denied', 'unavailable']) {
        n = 0;
        await expectLater(
          retryRegisterLink<bool>(() async {
            n++;
            throw FirebaseException(plugin: 'cloud_firestore', code: code);
          }),
          throwsA(isA<FirebaseException>()),
        );
        expect(n, code == 'permission-denied' ? 1 : 2);
      }
    },
  );

  test(
    'source identity survives edits and separates same-name records',
    () async {
      SharedPreferences.setMockInitialValues({});
      Purchase item(String id, int cost) => Purchase(
        id: id,
        name: 'Paper',
        retailer: 'Vendor',
        cents: cost,
        date: DateTime(2026),
      );
      await EntryStore.savePurchases([item('one', 500), item('two', 500)]);
      final rows = await originals(Desk.stock);
      expect(rows.length, 2);
      expect(rows.first.id, isNot(rows.last.id));
      await EntryStore.savePurchases([item('one', 600)]);
      final updated = (await originals(Desk.stock)).single;
      expect(updated.id, rows.first.id);
      expect(updated.value, 600);
      expect(SourceRow.key(['a:b', 'c']), isNot(SourceRow.key(['a', 'b:c'])));
    },
  );
  test('restored copies, partial transfers and ID conflicts', () {
    final day = DateTime(2026, 2, 1);
    final e = change(
      desk: Desk.fees,
      label: 'A',
      task: Task.charge,
      id: 'original-1234',
      actor: 'device',
      now: day,
      amount: 3000,
    );
    final f = change(
      desk: Desk.fees,
      label: 'A',
      task: Task.collect,
      id: 'second-12345',
      actor: 'device',
      now: day,
      amount: 1000,
      pay: Pay.cash,
      previous: e,
    );
    DeskEvent copy(DeskEvent row) => DeskEvent({
      ...row.data,
      'at': DateTime(2026, 3).millisecondsSinceEpoch,
      'originalAt': row.data['at'],
      'actor': 'owner',
    });
    final local = DeskBook([e, f, f]);
    expect(
      pendingRegisterEvents(
        local,
        DeskBook([copy(e)]),
        'owner',
      ).events.single.id,
      f.id,
    );
    final done = DeskBook([copy(e), copy(f)]);
    expect(pendingRegisterEvents(local, done, 'owner').events, isEmpty);
    expect(done.total(day, Pay.cash), 1000);
    expect(done.total(DateTime(2026, 3), Pay.cash), 0);
    expect(
      () => pendingRegisterEvents(
        DeskBook([
          DeskEvent({...e.data, 'amount': 5}),
        ]),
        done,
        'owner',
      ),
      throwsStateError,
    );
  });
  test('all register strings have every locale', () {
    for (final entry in businessStrings.entries.where(
      (e) => e.key.startsWith('desk_') || e.key.startsWith('bridge_'),
    )) {
      for (final lang in AppLang.values) {
        expect(entry.value[lang], isNotEmpty, reason: '${entry.key} $lang');
      }
    }
  });
}
