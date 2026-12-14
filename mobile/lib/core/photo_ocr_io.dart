import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import 'bill_scan_common.dart';
import 'ocr_text.dart';
import 'photo_ocr_common.dart';
import 'photo_types.dart';

Future<RecognizedPhoto> recognizePhoto({required bool camera}) async {
  final XFile? file;
  try {
    file = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 2000,
      maxHeight: 2000,
      imageQuality: 95,
    );
  } catch (e) {
    throw BillScanException(
      'The camera or photo library could not be opened. Details: $e',
    );
  }
  if (file == null) throw const BillScanException('No photo was chosen.');
  return recognizeImage(file);
}

/// Recognize an already selected image with the same pipeline as the picker.
Future<RecognizedPhoto> recognizeImage(XFile file) async {
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final result = await recognizer.processImage(
      InputImage.fromFilePath(file.path),
    );
    final lines = [
      for (final block in result.blocks)
        for (final line in block.lines)
          OcrLine(
            line.text,
            left: line.boundingBox.left,
            top: line.boundingBox.top,
            height: line.boundingBox.height,
          ),
    ];
    final text = normalizeOcrText(
      lines.isEmpty ? result.text : orderedOcrText(lines),
    ).trim();
    if (text.isEmpty)
      throw const BillScanException(
        'No text was found. Try a flatter, brighter photo, or type the details.',
      );
    final mime =
        file.mimeType ??
        (file.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg');
    return RecognizedPhoto(
      PickedPhoto(await file.readAsBytes(), mime),
      text,
      lines.isEmpty ? text.split('\n') : orderedOcrFragments(lines),
    );
  } on BillScanException {
    rethrow;
  } catch (e) {
    throw BillScanException('The photo could not be read. Details: $e');
  } finally {
    await recognizer.close();
  }
}
