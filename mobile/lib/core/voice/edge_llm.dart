import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';

import 'llm_command.dart';


export 'model_download.dart';

/// On-device Gemma 3 1B (LiteRT .litertlm, about 0.6 GB). Runs with no internet and no server.
/// Gemma is a gated model: the Hugging Face account must accept Google's licence, and the build must be given
/// --dart-define=HUGGINGFACE_TOKEN=... for private development only. This embeds the token
/// in the binary; release CI intentionally supplies none. Installed models still run offline.
const assistantModelFile = 'Gemma3-1B-IT_multi-prefill-seq_q4_ekv4096.litertlm';
const assistantModelUrl =
    'https://huggingface.co/litert-community/Gemma3-1B-IT/resolve/main/Gemma3-1B-IT_multi-prefill-seq_q4_ekv4096.litertlm';
const _huggingFaceToken = String.fromEnvironment('HUGGINGFACE_TOKEN');

/// Whether this build was given a Hugging Face token, which the gated model download needs.
bool get assistantTokenSet => _huggingFaceToken.isNotEmpty;

/// Registers the LiteRT engine. Call once at start. Safe to call when no model is installed yet.
Future<void> initOnDeviceAssistant() {
  return FlutterEdgeAi.initialize(
    inferenceEngines: const [LiteRtLmEngine()],
    huggingFaceToken: _huggingFaceToken.isEmpty ? null : _huggingFaceToken,
  );
}

/// Whether the model file is on the phone.
Future<bool> assistantModelInstalled() => FlutterEdgeAi.isModelInstalled(assistantModelFile);

/// The Hugging Face token this build was given, for the download's Authorization header.
String get assistantHuggingFaceToken => _huggingFaceToken;

/// Registers a model file that is already complete on the phone. The file is used where it is, not copied.
/// The app downloads it itself (see model_download.dart), so the plugin's own progress is not needed.
Future<void> installAssistantModelFromFile(String path) {
  return FlutterEdgeAi.installModel(
    modelType: ModelType.gemmaIt,
    fileType: ModelFileType.litertlm,
  ).fromFile(path).install();
}

/// The model running on the phone. Each question gets its own short chat, so earlier questions do not leak in.
class EdgeGemmaLlm implements LocalLlm {
  const EdgeGemmaLlm();

  @override
  Future<bool> ready() async {
    try {
      return FlutterEdgeAi.hasActiveModel() && await assistantModelInstalled();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String> complete(String prompt) async {
    final model = await FlutterEdgeAi.getActiveModel(maxTokens: 2048);
    final chat = await model.openChat(temperature: 0.1, topK: 1);
    try {
      await chat.addQueryChunk(Message.text(text: prompt, isUser: true));
      final reply = await chat.generateChatResponse();
      return reply is TextResponse ? reply.token : '';
    } finally {
      await chat.close();
    }
  }
}
