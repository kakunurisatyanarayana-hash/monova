import 'voice_parser.dart';
import 'voice_diagnostics.dart';

/// A language model that reads a sentence and returns one [VoiceCommand]. The phone
/// attaches an optional on-device Gemma adapter; web uses local rules. Whatever it returns goes through the same planner, preview and Confirm steps as rule-based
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

/// Known local actions win, including incomplete commands that need clarification.
/// Only unknown input reaches the optional model. Failure always returns to rules.
Future<VoiceCommand> understandVoice(
  String text, {
  required DateTime today,
  AssistantModel model = const NoAssistantModel(),
  Duration modelTimeout = const Duration(seconds: 12),
}) async {
  final local = parseVoice(text, today: today);
  if (text.trim().isEmpty ||
      local.needsLedgerClarification ||
      local.action != VoiceAction.unknown ||
      hasInvalidVoiceNumbers(text)) {
    return local;
  }
  Future<VoiceCommand?> askModel() async {
    if (!await model.available()) return null;
    return model.understand(text, today);
  }

  try {
    final fromModel = await askModel().timeout(modelTimeout);
    if (fromModel != null && fromModel.action != VoiceAction.unknown) {
      return fromModel;
    }
  } catch (error) {
    voiceFailure('optional model; using local rules', error);
  }
  return local;
}
