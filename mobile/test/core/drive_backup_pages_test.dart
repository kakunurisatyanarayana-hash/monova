import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/drive_backup.dart';

void main() {
  test('restore lists more than 30 backups across all pages', () async {
    final requests = <String?>[];
    final files = await loadDriveBackupPages((token) async {
      requests.add(token);
      final start = token == null ? 0 : 30;
      return {
        'files': [
          for (var i = start; i < start + 30; i++)
            {'id': '$i', 'name': 'MONOVA-$i.monova'},
        ],
        if (token == null) 'nextPageToken': 'older',
      };
    });
    expect(requests, [null, 'older']);
    expect(files, hasLength(60));
    expect(files.last['id'], '59');
  });

  test(
    'a later-page network failure does not return a partial recovery list',
    () async {
      await expectLater(
        loadDriveBackupPages((token) async {
          if (token != null) throw StateError('offline');
          return {
            'files': [
              {'id': 'first', 'name': 'First'},
            ],
            'nextPageToken': 'older',
          };
        }),
        throwsStateError,
      );
    },
  );

  test('overlapping pages do not duplicate a backup', () async {
    final files = await loadDriveBackupPages(
      (token) async => {
        'files': [
          {'id': 'same', 'name': 'Backup'},
        ],
        if (token == null) 'nextPageToken': 'older',
      },
    );
    expect(files, hasLength(1));
  });

  test('a repeated page token cannot loop forever', () async {
    await expectLater(
      loadDriveBackupPages((_) async => {'files': [], 'nextPageToken': 'same'}),
      throwsFormatException,
    );
  });
}
