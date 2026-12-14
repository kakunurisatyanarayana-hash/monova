import 'dart:async';
import 'dart:js_interop';

import 'package:image_picker/image_picker.dart';
import 'package:web/web.dart' as web;

import 'bill_scan_common.dart';
import 'photo_ocr_common.dart';
import 'photo_types.dart';
import 'ocr_text.dart';

/// The parts of a Tesseract.js result that the app reads.
extension type TesseractData(JSObject _) implements JSObject {
  external JSString get text;
}

extension type TesseractResult(JSObject _) implements JSObject {
  external TesseractData get data;
}

/// Browser version: reads the photo with Tesseract.js. The script is loaded only when a photo is scanned,
/// so it does not slow down the first screen of every visit.
@JS('Tesseract.recognize')
external JSPromise<TesseractResult> _tesseractRecognize(
  JSString image,
  JSString language,
);

const _tesseractUrl =
    'https://cdnjs.cloudflare.com/ajax/libs/tesseract.js/5.1.1/tesseract.min.js';

@JS('window.Tesseract')
external JSAny? get _tesseractGlobal;

Future<void>? _loading;
Future<void> _loadTesseract() =>
    _loading ??= _loadScript().catchError((Object e) {
      _loading = null;
      throw e;
    });

Future<void> _loadScript() async {
  if (_tesseractGlobal != null) return;
  final loaded = Completer<void>();
  final script = web.document.createElement('script') as web.HTMLScriptElement;
  script.src = _tesseractUrl;
  script.async = true;
  script.onload = ((
    web.Event _,
  ) => loaded.isCompleted ? null : loaded.complete()).toJS;
  script.onerror =
      ((web.Event _) => loaded.isCompleted
              ? null
              : loaded.completeError(
                  const BillScanException(
                    'The text reader could not be downloaded. Check the internet connection, or type the details.',
                  ),
                ))
          .toJS;
  web.document.head!.appendChild(script);
  try {
    await loaded.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        throw const BillScanException(
          'The text reader took too long to download. Check the internet connection, or type the details.',
        );
      },
    );
  } catch (_) {
    script.remove();
    rethrow;
  }
}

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
  try {
    await _loadTesseract();
    final result = await _tesseractRecognize(
      file.path.toJS,
      'eng'.toJS,
    ).toDart.timeout(const Duration(seconds: 90));
    final text = normalizeOcrText(result.data.text.toDart).trim();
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
      text.split('\n'),
    );
  } on BillScanException {
    rethrow;
  } catch (e) {
    throw BillScanException(
      'The photo could not be read in this browser. Check the internet connection, or type the details. Details: $e',
    );
  }
}
