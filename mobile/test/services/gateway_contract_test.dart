import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/services/app_action_registry.dart';

void main() {
  test('gateway uses the same approved tools as the app', () {
    final file = File('../voice-gateway/tools.json');
    final tools = AppActionRegistry.geminiFunctionDeclarations;
    if (Platform.environment['MONOVA_EXPORT_TOOLS'] == '1') {
      file.writeAsStringSync('${const JsonEncoder.withIndent("  ").convert(tools)}\n');
    }
    expect(jsonDecode(file.readAsStringSync()), tools);
  });
}
