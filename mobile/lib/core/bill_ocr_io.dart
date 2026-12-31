import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'i18n.dart';
import 'ocr_text.dart';
import 'bill_scan_common.dart';
import 'bill_text_parser.dart';
import 'photo_ocr.dart';

Future<ParsedBill> scanBillPhoto({required bool camera}) async {
  final text = camera && Platform.isAndroid
      ? await readBillFrame()
      : (await recognizePhoto(camera: camera)).text;
  final parsed = parseBillText(text);
  if (parsed.isEmpty) {
    throw const BillScanException(
      'No bill details were found. Try a flatter, brighter photo, or type the details.',
    );
  }
  return parsed;
}

Future<String> readPhotoText({required bool camera}) async =>
    (await recognizePhoto(camera: camera)).text;

Future<String> readBillFrame() async {
  final json = await const MethodChannel('monova/bill_camera')
      .invokeMethod<String>('scan', {
        'scan': tr('ledger_led_scan_btn'),
        'cancel': tr('common_cancel'),
        'retry': tr('ledger_led_scan_none'),
      });
  if (json == null) throw const PhotoSelectionCancelled();
  return orderedOcrText(decodeCameraLines(json));
}

List<OcrLine> decodeCameraLines(String json) {
  final rows = (jsonDecode(json) as List).cast<List>();
  return rows
      .map(
        (row) => OcrLine(
          row[0] as String,
          left: (row[1] as num).toDouble(),
          top: (row[2] as num).toDouble(),
          height: (row[3] as num).toDouble(),
        ),
      )
      .toList();
}
