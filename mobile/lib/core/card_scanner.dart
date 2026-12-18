import 'card_text_parser.dart';
import 'photo_ocr.dart';
import 'card_camera_stub.dart' if (dart.library.io) 'card_camera_io.dart';
import 'photo_types.dart';

class CardScanResult {
  const CardScanResult(this.photo, this.parsed);
  final PickedPhoto photo;
  final ParsedCard parsed;
}

/// Recognition stays on the device, including browser card scanning.
Future<CardScanResult> scanCardPhoto({required bool camera}) async {
  final result =
      (camera ? await readCardFrame() : null) ??
      await recognizePhoto(camera: camera);
  return CardScanResult(
    result.photo,
    parseCardText(result.text, sourceLines: result.sourceLines),
  );
}
