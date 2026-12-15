import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
  responseDataCallback: (data) async {
    final directory = Platform.environment['MONOVA_VOICE_EVIDENCE'];
    if (directory != null) {
      await File('$directory/emulator-integration-results.json')
          .writeAsString(jsonEncode(data));
    }
  },
);
