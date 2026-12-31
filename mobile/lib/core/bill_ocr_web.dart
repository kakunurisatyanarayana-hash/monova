import 'bill_scan_common.dart';
import 'bill_text_parser.dart';
import 'photo_ocr.dart';

Future<ParsedBill> scanBillPhoto({required bool camera}) async {
  final photo = await recognizePhoto(camera: camera);
  final parsed = parseBillText(photo.text);
  if (parsed.isEmpty) {
    throw const BillScanException(
      'No bill details were found. Try a flatter, brighter photo, or type the details.',
    );
  }
  return parsed;
}

Future<String> readPhotoText({required bool camera}) async =>
    (await recognizePhoto(camera: camera)).text;
