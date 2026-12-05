import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/qr_payloads.dart';

void main() {
  test('a UPI payment code shows the payee, UPI ID and amount', () {
    final info = classifyScan('upi://pay?pa=shop@okaxis&pn=Ravi%20Stores&am=250.50&cu=INR');
    expect(info.kind, ScanKind.text);
    expect(info.title, 'UPI payment to Ravi Stores');
    expect(info.detail, 'UPI ID shop@okaxis · Amount ₹250.50');
    expect(info.openable, isFalse);
  });

  test('a UPI code without an amount says so', () {
    final info = classifyScan('upi://pay?pa=shop@okaxis');
    expect(info.title, 'UPI payment code');
    expect(info.detail, 'UPI ID shop@okaxis');
  });

  test('a long number is a barcode number', () {
    final info = classifyScan('8901234567890');
    expect(info.kind, ScanKind.text);
    expect(info.title, 'Barcode number');
    expect(info.detail, '8901234567890');
  });

  test('a web link is still openable after the user confirms', () {
    final info = classifyScan('https://example.com/offer');
    expect(info.kind, ScanKind.web);
    expect(info.openable, isTrue);
  });

  test('plain text is shown as text', () {
    final info = classifyScan('Gate 4, ask at the desk');
    expect(info.kind, ScanKind.text);
    expect(info.detail, 'Gate 4, ask at the desk');
  });
}
