import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/card_text_parser.dart';
import 'package:monova_app/core/bill_text_parser.dart';
import 'package:monova_app/core/agri/bag_text.dart';
import 'package:monova_app/core/ocr_text.dart';
import 'package:monova_app/core/scan_suggestion.dart';

void main() {
  test(
    'card number survives four printed lines, two rows and OCR substitutions',
    () {
      for (final value in [
        '4111\n1111\n1111\n1111',
        '41111111\n11111111',
        '4111 1111\n1111 1111',
        '4I11 1111 1111 1111',
      ]) {
        expect(
          parseCardText('$value\nName on card: Asha Rao').digits,
          '4111111111111111',
          reason: value,
        );
        expect(
          parseCardText('$value\nName on card: Asha Rao').holder,
          'Asha Rao',
        );
      }
    },
  );
  test(
    'no short fragments, account or telephone numbers, or conflicting PANs',
    () {
      expect(parseCardText('4111\n1111\n1111').digits, isNull);
      expect(
        parseCardText('Phone 4111111111111111\nAccount 5500000000000004')
            .digits,
        isNull,
      );
      expect(
        parseCardText('4111111111111111\n5500000000000004').digits,
        isNull,
      );
      expect(parseCardText('0000000000000000').digits, isNull);
      expect(
        parseCardText('CVV 123\n4111111111111111\nMobile 9876543210').digits,
        '4111111111111111',
      );
    },
  );
  test(
    'Amex and mixed case split holder, issue date does not become expiry',
    () {
      final p = parseCardText(
        '3782 822463 10005\nVALID FROM 01/24\nVALID THRU\n08/29\nName on card\nRavi\nKumar',
      );
      expect(p.digits, '378282246310005');
      expect(p.holder, 'Ravi Kumar');
      expect(p.expiryMonth, 8);
      expect(p.expiryYear, 2029);
    },
  );
  test('Unicode digits and spacing normalize without changing names', () {
    expect(
      parseCardText('４１１１\u202f１１１１\u202f１１１１\u202f１１１１\nName: José Rao')
          .digits,
      '4111111111111111',
    );
    expect(parseCardText('Name: José Rao').holder, 'José Rao');
  });
  test('bill uses payable total across lines, not reference, subtotal or quantity', () {
    final p = parseBillText(
      'Invoice No 7654321\nPhone 9876543210\nSubtotal 900\nTotal Qty 12\nGrand Total\nRs 1,250.00\nBill to\nAsha Rao\nDate 2026-12-14',
    );
    expect(p.amountRupees, 1250);
    expect(p.billerName, 'Asha Rao');
    expect(p.date, DateTime(2026, 12, 14));
    expect(
      parseBillText(
        'Invoice No 125\nPhone 9876543210\nGSTIN 22AAAAA1234A1Z5\nTotal Qty 12',
      ).amountRupees,
      isNull,
    );
  });
  test(
    'bill rejects conflicting totals and invalid dates, ignores tax percentage',
    () {
      expect(parseBillText('Total 500\nTotal 600').amountRupees, isNull);
      expect(parseBillText('Date 31/02/2026').date, isNull);
      expect(parseBillText('Grand Total Rs 1250 Tax 5%').amountRupees, 1250);
      expect(
        parseBillText('Due Date 15/12/2026\nBill Date 14/12/2026').date,
        DateTime(2026, 12, 14),
      );
    },
  );
  test('weights retain two real values and exclude totals and references', () {
    expect(
      parseBagWeightText('Invoice 125\nRate 25\nTotal 120\n52 53.5\n3. 54.5'),
      [52, 53.5, 54.5],
    );
  });
  test('OCR geometry joins columns in a row without mixing different rows', () {
    const lines = [
      OcrLine('1250', left: 200, top: 100, height: 20),
      OcrLine('4111', left: 0, top: 20, height: 20),
      OcrLine('1111', left: 80, top: 20, height: 20),
      OcrLine('Grand Total', left: 0, top: 100, height: 20),
    ];
    expect(orderedOcrText(lines), '4111 1111\nGrand Total 1250');
    expect(orderedOcrFragments(lines), ['4111', '1111', 'Grand Total', '1250']);
  });
  test('rescan replaces old suggestions while preserving manual and concurrent edits', () {
    final f = ScanSuggestion<String>();
    expect(
      f.apply(current: '', before: '', suggested: 'scan one', empty: true),
      'scan one',
    );
    expect(
      f.apply(
        current: 'scan one',
        before: 'scan one',
        suggested: 'scan two',
        empty: false,
      ),
      'scan two',
    );
    expect(
      f.apply(
        current: 'typed',
        before: 'typed',
        suggested: 'scan three',
        empty: false,
      ),
      'typed',
    );
    expect(
      f.apply(
        current: 'typed while scanning',
        before: 'scan two',
        suggested: 'scan four',
        empty: false,
      ),
      'typed while scanning',
    );
    expect(
      f.apply(
        current: 'scan two',
        before: 'scan two',
        suggested: null,
        empty: false,
      ),
      'scan two',
    );
  });
}
