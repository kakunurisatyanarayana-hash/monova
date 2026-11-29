import 'dart:io';
import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/credit_ledger.dart';
import 'package:monova_app/core/sync/sync_transport.dart';
import 'package:monova_app/data/db/drift_ledger_repository.dart';
import 'package:monova_app/data/db/monova_database.dart';
import 'package:monova_app/data/db/outbox_repository.dart';
import 'package:monova_app/data/db/sync_client.dart';

/// Runs the phone's real sync code against a running server (the local one in development).
/// It is skipped unless MONOVA_LIVE_SYNC is set, for example to http://localhost:5080.
/// The server must run in Development mode, because the test uses the X-Dev-Owner header.
void main() {
  final server = Platform.environment['MONOVA_LIVE_SYNC'];

  test('a customer and a bill saved on one phone reach a second phone through the server', () async {
    final owner = 'live-${math.Random.secure().nextInt(1 << 30)}';
    final phoneA = MonovaDatabase(NativeDatabase.memory());
    final phoneB = MonovaDatabase(NativeDatabase.memory());
    addTearDown(() async {
      await phoneA.close();
      await phoneB.close();
    });

    final customer = CreditAccount(
      id: '6f1c2b1e-0000-4000-8000-00000000c001',
      name: 'Live test customer',
      phone: '',
      annualRatePercent: 24,
      compound: false,
      bills: [
        CreditBill(
          id: '6f1c2b1e-0000-4000-8000-00000000b001',
          date: DateTime(2026, 1, 5),
          billerName: 'Live test customer',
          description: 'Urea 2 bags',
          amountCents: 100000,
          finalCents: 100000,
          notes: '',
          edits: const [],
        ),
      ],
      payments: const [],
    );

    // Phone A saves the customer book. The save queues the changes.
    await DriftLedgerRepository(phoneA).saveAll([customer]);
    expect(await OutboxRepository(phoneA).pendingCount(), 2);

    // Phone A sends its queue to the server.
    final clientA = SyncClient(
      db: phoneA,
      transport: DioSyncTransport(baseUrl: server!, devOwner: owner),
      cursor: MemorySyncCursor(),
    );
    final sent = await clientA.syncOnce();
    expect(sent.sent, 2);
    expect(sent.needsAttention, isFalse);
    expect(await OutboxRepository(phoneA).pendingCount(), 0);

    // Phone B, same owner, starts from nothing and pulls.
    final clientB = SyncClient(
      db: phoneB,
      transport: DioSyncTransport(baseUrl: server, devOwner: owner),
      cursor: MemorySyncCursor(),
    );
    final pulled = await clientB.syncOnce();
    expect(pulled.pulled, 2);

    final back = (await DriftLedgerRepository(phoneB).loadAll()).single;
    expect(back.name, 'Live test customer');
    expect(back.bills.single.amountCents, 100000);
    expect(back.bills.single.date, DateTime(2026, 1, 5));
  }, skip: server == null ? 'Set MONOVA_LIVE_SYNC to the running server address to run this test.' : false);
}
