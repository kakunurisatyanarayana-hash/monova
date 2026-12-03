import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/voice/voice_parser.dart';

void main() {
  final today = DateTime(2026, 12, 1);

  test('Telugu-English: add bags for a customer, with the day said', () {
    final c = parseVoice('Ravi customer ki today 50 bags add cheyyi', today: today);
    expect(c.action, VoiceAction.addBags);
    expect(c.customerText, 'Ravi');
    expect(c.bags, 50);
    expect(c.day, today);
    // Crop and field are not said, so they are asked for.
    expect(c.missing, containsAll(['crop', 'field']));
  });

  test('bags with crop and field said: nothing is missing', () {
    final c = parseVoice('Ravi ki today 50 bags paddy field Ravi lo add', today: today);
    expect(c.action, VoiceAction.addBags);
    expect(c.cropText, 'Paddy');
    expect(c.bags, 50);
    expect(c.missing, isEmpty);
  });

  test('Telugu number words: aidu vanda bags', () {
    final c = parseVoice('Suresh ki today aidu vanda bastalu cotton', today: today);
    expect(c.action, VoiceAction.addBags);
    expect(c.bags, 500);
    expect(c.cropText, 'Cotton');
  });

  test('advance payment: 5000 rupees, and the day is asked when not said', () {
    final c = parseVoice('Ravi ki 5000 advance ichanu', today: today);
    expect(c.action, VoiceAction.advance);
    expect(c.customerText, 'Ravi');
    expect(c.amountPaise, 500000);
    expect(c.missing, ['day']);
  });

  test('a bag count is never read as money', () {
    final c = parseVoice('Ravi 50 bags today', today: today);
    expect(c.amountPaise, isNull);
  });

  test('pending amount question is a read-only query', () {
    final c = parseVoice("Ravi's total pending amount entha?", today: today);
    expect(c.action, VoiceAction.pendingQuery);
    expect(c.customerText, 'Ravi');
    expect(c.missing, isEmpty);
  });

  test('Hindi: advance and pending words', () {
    final spoken = parseVoice('Ravi ko paanch hazar diya aaj', today: today);
    expect(spoken.action, VoiceAction.advance);
    expect(spoken.amountPaise, 500000);
    expect(spoken.day, today);
    final digits = parseVoice('Ravi ko 5000 advance diya aaj', today: today);
    expect(digits.amountPaise, 500000);
  });

  test('Telugu script: pending question', () {
    final c = parseVoice('రవి బాకీ ఎంత', today: today);
    expect(c.action, VoiceAction.pendingQuery);
    expect(c.customerText, 'రవి');
  });

  test('yesterday is recognised for harvest records', () {
    final c = parseVoice('Yesterday harvest records chupinchu', today: today);
    expect(c.action, VoiceAction.harvestQuery);
    expect(c.day, DateTime(2026, 11, 30));
  });

  test('rent payment for a tenant', () {
    final c = parseVoice('Kiran rent 6000 paid today', today: today);
    expect(c.action, VoiceAction.rentPayment);
    expect(c.customerText, 'Kiran');
    expect(c.amountPaise, 600000);
    expect(c.day, today);
  });

  test('3 sharing vacancy question, in English and with the word triple', () {
    expect(parseVoice('which 3 sharing rooms have vacancy', today: today).sharing, 3);
    final t = parseVoice('any triple sharing vacant room', today: today);
    expect(t.action, VoiceAction.vacancyQuery);
    expect(t.sharing, 3);
  });

  test('vacancy question with no sharing given asks about all rooms', () {
    final c = parseVoice('show vacancy in rooms', today: today);
    expect(c.action, VoiceAction.vacancyQuery);
    expect(c.sharing, isNull);
  });

  test('open a screen: English, a bare screen name, and Telugu "kholo"', () {
    final open = parseVoice('open rooms', today: today);
    expect(open.action, VoiceAction.openScreen);
    expect(open.route, '/property');
    expect(open.screenLabel, 'Properties and rooms');

    final bare = parseVoice('labour', today: today);
    expect(bare.action, VoiceAction.openScreen);
    expect(bare.route, '/farm/labour');

    final telugu = parseVoice('settings kholo', today: today);
    expect(telugu.route, '/settings');

    final hindi = parseVoice('लोन खोलो', today: today);
    expect(hindi.route, '/loans');
  });

  test('"show available rooms" is still a vacancy question, not a screen', () {
    final c = parseVoice('show available rooms', today: today);
    expect(c.action, VoiceAction.vacancyQuery);
  });

  test('lakh: two lakh rupees advance', () {
    final c = parseVoice('Ravi ki two lakh advance ichanu', today: today);
    expect(c.action, VoiceAction.advance);
    expect(c.amountPaise, 20000000);
    expect(readNumber(['two', 'lakh']), 200000);
  });

  test('an unclear sentence is unknown, not guessed', () {
    expect(parseVoice('hello there', today: today).action, VoiceAction.unknown);
  });

  test('Indian money forms: rupee sign, rs, rupees, commas and number words', () {
    int? paiseOf(String s) => parseVoice(s, today: today).amountPaise;
    expect(paiseOf('Ravi ki ₹500 advance ichanu today'), 50000);
    expect(paiseOf('Ravi ki 500 rs advance ichanu today'), 50000);
    expect(paiseOf('Ravi ki 500 rupees advance ichanu today'), 50000);
    expect(paiseOf('Ravi ki 1,500 advance ichanu today'), 150000);
    expect(paiseOf('Ravi ki 1,00,000 advance ichanu today'), 10000000);
    expect(paiseOf('Ravi ki five hundred advance ichanu today'), 50000);
    expect(paiseOf('Ravi ko paanch sau advance diya aaj'), 50000);
  });

  test('currency words are not read as the customer name', () {
    final c = parseVoice('500 rupees Ravi advance ichanu today', today: today);
    expect(c.action, VoiceAction.advance);
    expect(c.customerText, 'Ravi');
    expect(c.amountPaise, 50000);
    final sign = parseVoice('₹500 Ravi advance today', today: today);
    expect(sign.customerText, 'Ravi');
    expect(sign.amountPaise, 50000);
  });

  test('digits and words mix: two hundred fifty', () {
    expect(readNumber(['two', 'hundred', 'fifty']), 250);
    expect(readNumber(['five', 'thousand']), 5000);
    expect(readNumber(['1200']), 1200);
    expect(readNumber(['hello']), isNull);
  });
}
