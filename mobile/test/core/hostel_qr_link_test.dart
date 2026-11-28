import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/public_complaints.dart';

void main() {
  test(
    'the hostel link names no room, so one printed code serves every room',
    () {
      final link = complaintFormLink(
        'https://monova.example',
        code: 'ABCDEFGH',
        phone: '+91 98480 12345',
        hostelName: 'Sri Lakshmi PG',
      );
      expect(link.contains('r='), isFalse);
      expect(link.contains('f='), isFalse);
      final q = readFormQuery(
        Uri.parse(link).fragment
            .split('?')
            .last
            .split('&')
            .fold<Map<String, String>>({}, (m, p) {
              final kv = p.split('=');
              m[kv[0]] = Uri.decodeComponent(kv[1]);
              return m;
            }),
      );
      expect(q, isNotNull);
      expect(q!.code, 'ABCDEFGH');
      expect(q.phone, '919848012345');
      expect(q.room, isEmpty);
      expect(q.floor, isNull);
      expect(q.hostelName, 'Sri Lakshmi PG');
    },
  );

  test('an old per-room code still preselects its room', () {
    final q = readFormQuery({'r': '204', 'f': '2', 'h': 'ABCDEFGH'});
    expect(q, isNotNull);
    expect(q!.room, '204');
    expect(q.floor, 2);
  });

  test('a link that names no hostel is rejected', () {
    expect(readFormQuery({}), isNull);
    expect(readFormQuery({'h': 'SHORT'}), isNull);
  });

  test('the room list round-trips through the shared record', () {
    final rooms = <HostelRoom>[
      (number: '101', floor: 1),
      (number: 'G2', floor: 0),
    ];
    final stored = hostelRoomsToStore(rooms);
    expect(stored, [
      {'n': '101', 'f': 1},
      {'n': 'G2', 'f': 0},
    ]);
    expect(hostelRoomsFromStore(stored).map((r) => r.number), ['101', 'G2']);
  });

  test('bad entries in the stored room list are skipped', () {
    expect(hostelRoomsFromStore(null), isEmpty);
    expect(
      hostelRoomsFromStore([
        {'n': '', 'f': 1},
        {'n': '102', 'f': 'one'},
        'junk',
        {'n': '103', 'f': 1},
      ]).map((r) => r.number),
      ['103'],
    );
  });
}
