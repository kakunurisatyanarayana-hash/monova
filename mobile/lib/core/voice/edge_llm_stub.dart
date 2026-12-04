import 'llm_command.dart';
import 'model_progress.dart';

export 'model_progress.dart';

/// Web has no model download. The settings card shows nothing to resume.
Future<ModelDownloadProgress> savedModelDownloadProgress() async => const ModelDownloadProgress(0, 0);

class ModelDownloader {
  bool get wasCancelled => false;

  void cancel() {}

  Future<void> run({required void Function(ModelDownloadProgress) onProgress}) async {
    throw UnsupportedError('The on-device assistant model is only available in the Android app.');
  }
}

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
