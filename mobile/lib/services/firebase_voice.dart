import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

import '../core/voice/local_commands.dart';
import 'app_action_registry.dart';

/// Built only from the same actions that the client checks before navigation.
List<FunctionDeclaration> firebaseVoiceTools() {
  Schema field(Map spec) {
    final description = spec['description'] as String?;
    if (spec['enum'] != null) {
      return Schema.enumString(
        enumValues: List<String>.from(spec['enum']),
        description: description,
      );
    }
    return switch (spec['type']) {
      'NUMBER' => Schema.number(description: description),
      'INTEGER' => Schema.integer(description: description),
      'BOOLEAN' => Schema.boolean(description: description),
      'STRING' => Schema.string(description: description),
      _ => throw FormatException('Unknown voice parameter'),
    };
  }

  return AppActionRegistry.geminiFunctionDeclarations
      .where((tool) => tool['name'] != 'search_app')
      .map((tool) {
        final params = tool['parameters'] as Map;
        final fields = Map<String, dynamic>.from(params['properties'] as Map);
        final required = List<String>.from(params['required'] ?? []);
        // Never ask the model to choose a saved record.
        fields.remove('id');
        return FunctionDeclaration(
          tool['name'] as String,
          tool['description'] as String,
          parameters: fields.map(
            (name, spec) => MapEntry(name, field(spec as Map)),
          ),
          optionalParameters: fields.keys
              .where((k) => !required.contains(k))
              .toList(),
        );
      })
      .toList();
}

Future<void>? _activation;
Future<void> _activate() async {
  const site = String.fromEnvironment('MONOVA_RECAPTCHA_SITE_KEY');
  const emulator = bool.fromEnvironment('MONOVA_TEST_EMULATOR');
  if (kIsWeb && site.isEmpty) throw StateError('App Check site missing');
  await FirebaseAppCheck.instance.activate(
    providerAndroid: emulator
        ? const AndroidDebugProvider()
        : const AndroidPlayIntegrityProvider(),
    providerWeb: kIsWeb ? ReCaptchaEnterpriseProvider(site) : null,
  );
}

Future<Map<String, dynamic>?> firebaseCommand(
  String command,
  String modelName,
) async {
  if (!safeVoicePrompt(command)) return null;
  try {
    await (_activation ??= _activate());
  } catch (_) {
    _activation = null;
    rethrow;
  }
  final model = FirebaseAI.googleAI().generativeModel(
    model: modelName,
    tools: [Tool.functionDeclarations(firebaseVoiceTools())],
    systemInstruction: Content.system(
      'Choose one MONOVA tool. Understand English, Hindi, Telugu, Bengali, Marathi, Tamil, Kannada, Malayalam, Gujarati, Punjabi, Odia, Urdu, Assamese, mixed speech and Indian units. Never invent numbers, dates, rates or missing parameters. Do not claim to save anything. If unclear ask for clarification.',
    ),
    generationConfig: GenerationConfig(temperature: 0, maxOutputTokens: 1024),
  );
  final response = await model.generateContent([Content.text(command)]);
  final calls = response.functionCalls.toList();
  if (calls.length != 1 ||
      calls.single.args.containsKey('id') ||
      calls.single.name == 'search_app') {
    return null;
  }
  return {'name': calls.single.name, 'args': calls.single.args};
}
