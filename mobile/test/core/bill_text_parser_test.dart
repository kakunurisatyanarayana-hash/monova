import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/bill_text_parser.dart';

void main() {
  test('cafe discount and cash tendered do not replace the amount due', () {
    final cafe = parseBillText('''RIVER CAFE
Date 14/12/2026
Dosa 2 x 60.00
Tea 1 x 20.00
Sub Total 140.00
Discount 10.00
Grand Total Rs 130.00''');
    expect(cafe.amountRupees, 130);
    expect(cafe.itemsText, 'Dosa 2 x 60.00, Tea 1 x 20.00');
    expect(cafe.date, DateTime(2026, 12, 14));

    final grocery = parseBillText('''ANU MART
Date 04/08/2026
Rice 2 kg 160.00
Oil 1 L 145.50
TOTAL Rs 305.50
Cash 500.00
Change 194.50''');
    expect(grocery.amountRupees, 305.50);
    expect(grocery.itemsText, 'Rice 2 kg, Oil 1 L');
    expect(grocery.date, DateTime(2026, 8, 4));
  });

  test('keeps quantity and unit price together on a camera receipt', () {
    for (final item in ['Tea 2 x 50.00', 'Tea 2 × Rs 50.00']) {
      final bill = parseBillText('$item\nTOTAL Rs 100.00');
      expect(bill.itemsText, item);
      expect(bill.amountRupees, 100);
    }
  });

  test('reads date, total and biller from a typical printed bill', () {
    const text = '''
SHRI RAM FERTILIZERS
GSTIN 09ABCDE1234F1Z5
Bill No: 1043
Date: 12/09/2026
Name: Ramesh Kumar
Urea 2 bags        Rs 1,200.00
Total Amount: Rs 1,250.00
''';
    final p = parseBillText(text);
    expect(p.date, DateTime(2026, 9, 12));
    expect(p.amountRupees, 1250);
    expect(p.billerName, 'Ramesh Kumar');
    expect(p.isEmpty, isFalse);
  });

  test('reads a textual date and a grand total with a currency symbol', () {
    const text = '''
Date 3-Oct-2026
Bill to: Meena Devi
Grand Total ₹ 4,560.50
''';
    final p = parseBillText(text);
    expect(p.date, DateTime(2026, 10, 3));
    expect(p.amountRupees, 4560.5);
    expect(p.billerName, 'Meena Devi');
  });

  test('falls back to the largest amount when there is no total label', () {
    const text = '''
Pesticide 500
Fertiliser 2,300
Bag fee 40
''';
    final p = parseBillText(text);
    expect(p.amountRupees, 2300);
    expect(p.date, isNull);
    expect(p.billerName, isNull);
  });

  test('ignores a date when looking for the amount', () {
    const text = 'Date 12/09/2026\nSeed 180';
    final p = parseBillText(text);
    expect(p.amountRupees, 180);
    expect(p.date, DateTime(2026, 9, 12));
  });

  test('empty or unreadable text gives nothing', () {
    expect(parseBillText('').isEmpty, isTrue);
    expect(parseBillText('hello world').isEmpty, isTrue);
  });
  test('reads the item lines of a bill as what was bought', () {
    const text = '''
SHRI RAM FERTILIZERS
Bill No: 1043
Date: 12/09/2026
Name: Ramesh Kumar
Urea 2 bags        Rs 1,200.00
Pesticide 1 L      Rs 350.00
Total Amount: Rs 1,550.00
''';
    final p = parseBillText(text);
    expect(p.itemsText, contains('Urea 2 bags'));
    expect(p.itemsText, contains('Pesticide 1 L'));
    expect(p.itemsText, isNot(contains('Total')));
    expect(p.amountRupees, 1550);
  });
}
