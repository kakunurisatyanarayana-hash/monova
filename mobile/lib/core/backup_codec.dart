import 'customer_book_backup.dart';
import 'record_book.dart';
import 'record_backup.dart';

import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'card_store.dart';
import 'credit_ledger.dart';
import 'vault_store.dart';

const _backupPrefix = 'MONOVA-BACKUP-1:';

class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Everything a backup carries. Only data that lives on the device is included.
class BackupContents {
  const BackupContents({
    this.vault = const [],
    this.loanScenarios = const [],
    this.calcHistory = const [],
    this.cards = const [],
    this.records = const {},
    this.customerBook = const [],
    this.farm = const {},
  });

  /// Farm records (customers, fields, crops, workers, groups, labour jobs, bin). Kept in farm storage, keyed by storage key.
  final Map<String, List<Map<String, dynamic>>> farm;

  final List<VaultEntry> vault;
  final List<Map<String, dynamic>> loanScenarios;
  final List<Map<String, dynamic>> calcHistory;

  /// Card details and saved photos. Older backups may omit the optional photos.
  final List<CardRecord> cards;

  /// Records kept as plain lists on this device (finance, purchases, groups, bills, credit manager, property, reminders, complaints), keyed by storage key.
  final Map<String, List<Map<String, dynamic>>> records;

  /// The customer book (customers with their bills, payments and edit history), as plain maps. Kept in SQLite on this device.
  final List<Map<String, dynamic>> customerBook;

  Map<String, dynamic> toJson() => {
    'format': 'monova-backup',
    'version': 6,
    'createdAt': DateTime.now().toUtc().toIso8601String(),
    'vault': vault.map((e) => e.toJson()).toList(),
    'loanScenarios': loanScenarios,
    'calcHistory': calcHistory,
    'cards': cards.map((c) => c.toJson()).toList(),
    'records': records,
    'customerBook': customerBook,
    'farm': farm,
  };

  factory BackupContents.fromJson(Map<String, dynamic> j) {
    if (j['format'] != 'monova-backup') {
      throw const BackupException('This is not a MONOVA backup.');
    }
    if (j['version'] is num && (j['version'] as num) > 6) {
      throw const BackupException(
        'Update MONOVA before restoring this newer backup.',
      );
    }
    List<Map<String, dynamic>> maps(String key) =>
        ((j[key] as List<dynamic>?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
    return BackupContents(
      vault: maps('vault').map(VaultEntry.fromJson).toList(),
      loanScenarios: maps('loanScenarios'),
      calcHistory: maps('calcHistory'),
      cards: maps('cards').map(CardRecord.fromJson).toList(),
      records: {
        for (final e in ((j['records'] as Map?) ?? const {}).entries)
          '${e.key}': [
            for (final m in (e.value as List<dynamic>))
              Map<String, dynamic>.from(m as Map),
          ],
      },
      // Older backups (version 3 and before) have no customer book; they restore with none.
      customerBook: maps('customerBook'),
      // Backups before version 5 have no farm records.
      farm: {
        for (final e in ((j['farm'] as Map?) ?? const {}).entries)
          '${e.key}': [
            for (final m in (e.value as List<dynamic>))
              Map<String, dynamic>.from(m as Map),
          ],
      },
    );
  }
}

class MergeResult {
  const MergeResult({
    required this.merged,
    required this.vaultAdded,
    required this.scenariosAdded,
    required this.historyAdded,
    required this.cardsAdded,
    this.recordsAdded = 0,
    this.customersAdded = 0,
  });

  final BackupContents merged;
  final int vaultAdded;
  final int scenariosAdded;
  final int historyAdded;
  final int cardsAdded;
  final int recordsAdded;

  /// Customers, bills and payments added to the customer book.
  final int customersAdded;
}

/// Adds what the backup has and this device lacks. Nothing on this device is removed.
/// Vault entries match by id; when both copies exist the newer one wins. Lists match by exact content.
MergeResult mergeBackups(BackupContents current, BackupContents incoming) {
  final byId = {for (final e in current.vault) e.id: e};
  var vaultAdded = 0;
  for (final e in incoming.vault) {
    final existing = byId[e.id];
    if (existing == null) {
      byId[e.id] = e;
      vaultAdded++;
    } else if (e.updatedAt.isAfter(existing.updatedAt)) {
      byId[e.id] = e;
    }
  }

  List<Map<String, dynamic>> addMissing(
    List<Map<String, dynamic>> base,
    List<Map<String, dynamic>> extra,
    List<int> counter,
    int slot,
  ) {
    final keys = base.map(jsonEncode).toSet();
    final out = [...base];
    for (final item in extra) {
      if (keys.add(jsonEncode(item))) {
        out.add(item);
        counter[slot]++;
      }
    }
    return out;
  }

  final counts = [0, 0];
  final scenarios = addMissing(
    current.loanScenarios,
    incoming.loanScenarios,
    counts,
    0,
  );
  final history = addMissing(
    current.calcHistory,
    incoming.calcHistory,
    counts,
    1,
  );

  // A newer card replaces the device copy. Preserve its photo for older backups
  // that did not carry the optional photo fields.
  final cardById = {for (final c in current.cards) c.id: c};
  var cardsAdded = 0;
  for (final c in incoming.cards) {
    final existing = cardById[c.id];
    if (existing == null) {
      cardById[c.id] = c;
      cardsAdded++;
    } else if (c.updatedAt.isAfter(existing.updatedAt)) {
      cardById[c.id] = c.hasPhoto
          ? c
          : c.copyWith(
              photoBase64: existing.photoBase64,
              photoType: existing.photoType,
            );
    }
  }
  final cards = cardById.values.toList()
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  final extra = {...incoming.records};
  final separated = <String, List<Map<String, dynamic>>>{};
  var bookAdded = 0;
  for (final book in RecordBook.separate) {
    final key = book.customersKey;
    final rows = extra.remove(key);
    if (rows == null || rows.isEmpty) continue;
    final (accounts, count) = mergeCustomerBooks(
      [
        for (final row
            in current.records[key] ?? const <Map<String, dynamic>>[])
          CreditAccount.fromJson(row),
      ],
      [for (final row in rows) CreditAccount.fromJson(row)],
    );
    separated[key] = [for (final account in accounts) account.toJson()];
    bookAdded += count;
  }
  final (records, recordsAdded) = mergeRecordLists(current.records, extra);
  records.addAll(separated);
  final (farm, farmAdded) = mergeRecordLists(current.farm, incoming.farm);
  final (customers, customersAdded) = mergeCustomerBooks(
    [for (final m in current.customerBook) CreditAccount.fromJson(m)],
    [for (final m in incoming.customerBook) CreditAccount.fromJson(m)],
  );
  final vault = byId.values.toList()
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  return MergeResult(
    merged: BackupContents(
      vault: vault,
      loanScenarios: scenarios,
      calcHistory: history,
      cards: cards,
      records: records,
      customerBook: [for (final a in customers) a.toJson()],
      farm: farm,
    ),
    vaultAdded: vaultAdded,
    scenariosAdded: counts[0],
    historyAdded: counts[1],
    cardsAdded: cardsAdded,
    recordsAdded: recordsAdded + farmAdded,
    customersAdded: customersAdded + bookAdded,
  );
}

/// How many more characters a restore adds to the device's data. Browser storage counts characters, so this is the
/// number to reserve before writing. It is an estimate: it counts the whole backup, including data kept elsewhere,
/// so it can be a little high but never low for the data that goes to browser storage.
int restoreGrowthChars(BackupContents current, BackupContents merged) {
  final before = jsonEncode(current.toJson()).length;
  final after = jsonEncode(merged.toJson()).length;
  return after > before ? after - before : 0;
}

/// On web, the app keeps its data in browser storage, which is small (about 5 MB on most browsers). This tries to
/// reserve [extraChars] before a restore writes anything. If the browser refuses, it stops with a clear message and
/// nothing has been changed.
Future<void> checkBrowserSpace(int extraChars) async {
  if (extraChars <= 0) return;
  const probeKey = 'monova.restore.space-check';
  final prefs = await SharedPreferences.getInstance();
  try {
    if (!await prefs.setString(probeKey, 'x' * extraChars)) {
      throw StateError('Browser storage refused the restore space check.');
    }
  } catch (_) {
    final mb = (extraChars * 2 / (1024 * 1024)).toStringAsFixed(1);
    throw BackupException(
      'This browser does not have enough space to restore this backup (about $mb MB more is needed). '
      'Nothing was changed. Free space by removing data in this browser, or restore on the phone app.',
    );
  } finally {
    await prefs.remove(probeKey);
  }
}

/// Encrypts a backup with a passphrase (PBKDF2-SHA256 key, AES-256-GCM). The result is plain text that can be
/// copied and pasted. Without the passphrase the content cannot be read.
class BackupCodec {
  static const _iterations = 120000;
  static final _random = Random.secure();

  static List<int> _bytes(int n) =>
      List<int>.generate(n, (_) => _random.nextInt(256));

  static Future<SecretKey> _deriveKey(
    String passphrase,
    List<int> salt,
    int iterations,
  ) {
    return Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    ).deriveKeyFromPassword(password: passphrase, nonce: salt);
  }

  static Future<String> encrypt(
    BackupContents contents,
    String passphrase,
  ) async {
    final salt = _bytes(16);
    final nonce = _bytes(12);
    final key = await _deriveKey(passphrase, salt, _iterations);
    final box = await AesGcm.with256bits().encrypt(
      utf8.encode(jsonEncode(contents.toJson())),
      secretKey: key,
      nonce: nonce,
    );
    final envelope = {
      'iterations': _iterations,
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'data': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    };
    return '$_backupPrefix${base64Encode(utf8.encode(jsonEncode(envelope)))}';
  }

  static Future<BackupContents> decrypt(String text, String passphrase) async {
    final trimmed = text.trim();
    if (!trimmed.startsWith(_backupPrefix)) {
      throw const BackupException(
        'This is not a MONOVA backup. Copy the whole text from the backup screen.',
      );
    }
    try {
      final env = jsonDecode(
        utf8.decode(base64Decode(trimmed.substring(_backupPrefix.length))),
      ) as Map<String, dynamic>;
      final iterations = env['iterations'] as int;
      if (iterations < 10000 || iterations > 1000000) {
        throw const BackupException('Unsupported backup encryption settings.');
      }
      final key = await _deriveKey(
        passphrase,
        base64Decode(env['salt'] as String),
        env['iterations'] as int,
      );
      final clear = await AesGcm.with256bits().decrypt(
        SecretBox(
          base64Decode(env['data'] as String),
          nonce: base64Decode(env['nonce'] as String),
          mac: Mac(base64Decode(env['mac'] as String)),
        ),
        secretKey: key,
      );
      return BackupContents.fromJson(
        jsonDecode(utf8.decode(clear)) as Map<String, dynamic>,
      );
    } on BackupException {
      rethrow;
    } catch (_) {
      // Wrong passphrase and damaged text look the same from outside, so the message covers both.
      throw const BackupException(
        'Wrong passphrase, or the backup text was changed or cut short.',
      );
    }
  }
}
