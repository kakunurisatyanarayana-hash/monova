import 'llm_command.dart';

/// Web and other builds without the on-device model: nothing is installed and nothing can run.
const assistantTokenSet = false;

Future<void> initOnDeviceAssistant() async {}

Future<bool> assistantModelInstalled() async => false;

Future<void> installAssistantModel({void Function(int percent)? onProgress}) async {
  throw UnsupportedError('The on-device assistant model is only available in the Android app.');
}

class EdgeGemmaLlm implements LocalLlm {
  const EdgeGemmaLlm();

  @override
  Future<bool> ready() async => false;

  @override
  Future<String> complete(String prompt) async => '';
}
