import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/backup_codec.dart';

/// A backup with a lot of text must still encrypt, decrypt to the same data, and merge back in full.
void main() {
  test('a backup of about 2 MB of text round-trips exactly', () async {
    final notes = [
      for (var i = 0; i < 2000; i++)
        {'id': 'note-$i', 'text': 'Line $i. ${'lorem ipsum dolor sit amet ' * 30}', 'updatedAt': '2026-12-06T10:00:00Z'},
    ];
    final contents = BackupContents(records: {'notes': notes});

    final stopwatch = Stopwatch()..start();
    final text = await BackupCodec.encrypt(contents, 'a long passphrase');
    final back = await BackupCodec.decrypt(text, 'a long passphrase');
    stopwatch.stop();

    expect(back.records['notes'], hasLength(2000));
    expect(back.records['notes']!.last['text'], notes.last['text']);
    expect(back.records['notes']!.first['id'], 'note-0');
    // Generous bound: encrypting and decrypting a few MB must not take minutes.
    expect(stopwatch.elapsed.inSeconds, lessThan(60));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('merging a large backup into an empty device keeps every record', () async {
    final notes = [for (var i = 0; i < 1500; i++) {'id': 'n$i', 'text': 'Entry $i ${'x' * 400}'}];
    final incoming = BackupContents(records: {'notes': notes});
    final result = mergeBackups(const BackupContents(), incoming);
    expect(result.merged.records['notes'], hasLength(1500));
    expect(result.recordsAdded, 1500);
  });
}
