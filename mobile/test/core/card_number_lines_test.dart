import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/card_text_parser.dart';

void main() {
  test('four card rows keep the holder and expiry separate', () {
    final card = parseCardText(
      'TEST BANK\n4111\n1111\n1111\n1111\nVALID THRU 12/30\nANITA RAO',
    );
    expect(card.digits, '4111111111111111');
    expect(card.holder, 'ANITA RAO');
    expect(card.expiryMonth, 12);
    expect(card.expiryYear, 2030);
    expect(card.bank, 'TEST BANK');
  });
  test('helpline below a card is excluded', () {
    final card = parseCardText(
      'DEMO BANK\n5555 5555 5555 4444\nVALID THRU 09/31\nRAVI KUMAR\nHELPLINE 1800123456',
    );
    expect(card.digits, '5555555555554444');
    expect(card.holder, 'RAVI KUMAR');
    expect(card.expiryMonth, 9);
    expect(card.expiryYear, 2031);
    expect(card.bank, 'DEMO BANK');
  });

  test('a number printed in two rows is read in full', () {
    final p = parseCardText('4111 1111\n1111 1111\n12/28\nRAVI KUMAR\nHDFC BANK');
    expect(p.digits, '4111111111111111');
    expect(p.expiryMonth, 12);
    expect(p.expiryYear, 2028);
  });
  test('a number in one line with dashes is read in full', () {
    expect(parseCardText('4111-1111-1111-1111').digits, '4111111111111111');
  });
  test('a CVV printed after the number does not change it', () {
    expect(parseCardText('4111 1111 1111 1111 123').digits, '4111111111111111');
  });
  test('a phone number above the card does not hide it', () {
    expect(parseCardText('9876543210\n4111 1111 1111 1111').digits, '4111111111111111');
  });
}
