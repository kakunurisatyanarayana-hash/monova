import 'card_text_parser.dart';
import 'photo_ocr.dart';
import 'photo_types.dart';

class CardScanResult {
  const CardScanResult(this.photo, this.parsed);
  final PickedPhoto photo;
  final ParsedCard parsed;
}

/// Recognition stays on the device, including browser card scanning.
Future<CardScanResult> scanCardPhoto({required bool camera}) async {
  final result = await recognizePhoto(camera: camera);
  return CardScanResult(
    result.photo,
    parseCardText(result.text, sourceLines: result.sourceLines),
  );
}
