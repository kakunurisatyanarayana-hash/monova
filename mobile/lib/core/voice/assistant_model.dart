import 'voice_parser.dart';

/// A language model that reads a sentence and returns one [VoiceCommand]. It is optional, and no provider is
/// attached yet. Whatever it returns goes through the same planner, preview and Confirm steps as rule-based
/// commands, so a model can never save anything by itself.
abstract class AssistantModel {
  /// Whether the model can run right now on this device and build.
  Future<bool> available();

  /// Turns the sentence into a command. Returns null when the model cannot tell what is meant.
  Future<VoiceCommand?> understand(String text, DateTime today);
}

/// The default: no model. Every sentence goes to the rule-based parser.
class NoAssistantModel implements AssistantModel {
  const NoAssistantModel();

  @override
  Future<bool> available() async => false;

  @override
  Future<VoiceCommand?> understand(String text, DateTime today) async => null;
}

/// The model's answer when it has one, otherwise the rules. A model answer of "unknown" also falls back to the rules.
Future<VoiceCommand> understandVoice(
  String text, {
  required DateTime today,
  AssistantModel model = const NoAssistantModel(),
}) async {
  if (await model.available()) {
    final fromModel = await model.understand(text, today);
    if (fromModel != null && fromModel.action != VoiceAction.unknown) return fromModel;
  }
  return parseVoice(text, today: today);
}
