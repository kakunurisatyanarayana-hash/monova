import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:monova_app/core/voice/voice_input.dart';

import '../test/features/gemini_voice_integration_test.dart' as fixtures;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  fixtures.geminiVoiceIntegrationTests();
  testWidgets(
    'Android speech engine initializes with granted microphone permission',
    (tester) async {
      final input = DeviceVoiceInput();
      final ready = await input.init();
      binding.reportData = {'nativeSpeechAvailable': ready};
      expect(ready, true);
      await input.stop();
    },
  );
}
