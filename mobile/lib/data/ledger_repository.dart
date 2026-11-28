import '../core/credit_ledger.dart';

/// Where the customer book is kept on the phone. The screens depend on this interface, not on the storage behind it.
/// Today: the existing key-value store. Next: a SQLite database (Drift). Swapping the storage then changes only this file's implementation.
abstract class LedgerRepository {
  Future<List<CreditAccount>> loadAll();
  Future<void> saveAll(List<CreditAccount> accounts);
}

/// Current storage: the existing JSON list in the key-value store.
class KeyValueLedgerRepository implements LedgerRepository {
  const KeyValueLedgerRepository();

  @override
  Future<List<CreditAccount>> loadAll() => CreditLedgerStore.load();

  @override
  Future<void> saveAll(List<CreditAccount> accounts) =>
      CreditLedgerStore.save(accounts);
}

/// In-memory storage, used by tests to check the rules without touching the phone's storage.
class MemoryLedgerRepository implements LedgerRepository {
  MemoryLedgerRepository([List<CreditAccount> initial = const []])
    : _items = List.of(initial);

  List<CreditAccount> _items;

  @override
  Future<List<CreditAccount>> loadAll() async => List.of(_items);

  @override
  Future<void> saveAll(List<CreditAccount> accounts) async {
    _items = List.of(accounts);
  }
}
