import 'dart:io';

import 'package:flutter/services.dart';

import 'bill_ocr_io.dart';
import 'bill_scan_common.dart';
import 'i18n.dart';
import 'ocr_text.dart';
import 'photo_ocr_common.dart';
import 'photo_types.dart';

Future<RecognizedPhoto?> readCardFrame() async =>
    Platform.isAndroid ? captureAndroidCard() : null;

Future<RecognizedPhoto> captureAndroidCard() async {
  final frame = await const MethodChannel('monova/bill_camera')
      .invokeMapMethod<String, dynamic>('scan', {
        'card': true,
        'scan': tr('ledger_card_take'),
        'cancel': tr('common_cancel'),
        'retry': tr('ledger_card_scan_none'),
      });
  if (frame == null) throw const PhotoSelectionCancelled();
  final lines = decodeCameraLines(frame['lines'] as String);
  return RecognizedPhoto(
    PickedPhoto(frame['photo'] as Uint8List, 'image/jpeg'),
    orderedOcrText(lines),
    orderedOcrFragments(lines),
  );
}
