import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/qr_parts.dart';
import 'package:monova_app/core/qr_payloads.dart';

void main() {
  final inv = Invitation(
    id: 'w1',
    bride: 'Priya',
    groom: 'Ravi',
    date: DateTime(2026, 12, 18),
    venue: 'Sri Gardens',
    address: 'Main Road, Guntur',
    timings: '10:00 AM',
    schedule: const ['Muhurtham 10:30 AM', 'Lunch 1:00 PM'],
    message: 'Please join us',
    latitude: 16.3067,
    longitude: 80.4365,
  );

  test('readable text is plain words, not the Monova code', () {
    final text = invitationReadableText(inv);
    expect(text, startsWith('Wedding invitation'));
    expect(text, contains('Priya & Ravi'));
    expect(text, contains('18/12/2026  10:00 AM'));
    expect(text, contains('Sri Gardens, Main Road, Guntur'));
    expect(text, contains('Muhurtham 10:30 AM'));
    expect(text, contains('Map: https://www.google.com/maps'));
    expect(text.contains('MONOVA'), isFalse);
  });

  test('readable text fits in one code for a normal invitation', () {
    expect(qrTooLong(invitationReadableText(inv)), isNull);
    expect(splitIntoCodes(invitationReadableText(inv)).length, 1);
  });

  test('no map line when there is no location', () {
    final text = invitationReadableText(Invitation(id: 'x', bride: 'A', groom: 'B', date: DateTime(2026, 1, 1), venue: 'Hall'));
    expect(text.contains('Map:'), isFalse);
  });
}
