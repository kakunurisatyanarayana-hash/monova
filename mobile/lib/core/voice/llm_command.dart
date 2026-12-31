import 'dart:convert';

import 'app_screens.dart';
import 'assistant_model.dart';
import 'voice_parser.dart';

/// The engine that runs a language model on this phone. The package that provides it (for example flutter_gemma)
/// is attached behind this interface, so the rest of the assistant does not depend on one package.
abstract class LocalLlm {
  /// Whether the model file is installed and the engine can run now.
  Future<bool> ready();

  /// Returns the model's raw text reply to [prompt].
  Future<String> complete(String prompt);
}

/// Instructions for the model: the only actions it may choose, and the exact JSON shape to answer with.
String buildAssistantPrompt(String sentence, DateTime today) {
  final screens = [
    for (final (label, route, _) in appScreens) '$route ($label)',
  ].join(', ');
  final todayText =
      '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
  return '''
You control the MONOVA app. Read the user's sentence (English, Hindi, Telugu or mixed) and answer with ONE JSON object only, no other text.

Allowed "action" values:
- "openScreen": open a screen. Set "route" to one of: $screens.
- "addBags": add harvest bags for a customer. Needs customer, crop, field, bags, day.
- "advance": record an advance paid by a customer. Needs customer, amount_rupees, day.
- "rentPayment": record rent paid by a tenant. Needs customer (the tenant's name), amount_rupees, day.
- "pendingQuery": ask how much a customer or tenant owes.
- "vacancyQuery": ask which rooms have free beds. Set "sharing" to the beds per room if said (for example 3), else null.
- "roomOccupants": ask who is in a room. Set "room" to the room name as said (for example "3" or "G2").
- "festivalQuery": ask about festivals (this month or coming up). Answers only.
- "worldTimeQuery": ask the current time in a city or country. Set "city" to the place as said (for example "New York").
- "harvestQuery": ask for harvest lots of a day.
- "addSpending" or "addIncome": preview a money entry. Needs amount_rupees; optional category, description, day.
- "moneyQuery": answer a monthly money question. Set money_question to "spent", "income" or "left".
- "addCustomerBill": preview a customer's credit bill. Needs customer and amount_rupees.
- "customerBalance": answer what a saved customer owes. Needs customer.
- "unknown": use when the sentence is not about the app. Never guess.

JSON fields (use null when not said; never invent names, amounts or dates):
{"action": "...", "route": null, "customer": null, "crop": null, "field": null, "bags": null, "amount_rupees": null, "day": null, "sharing": null, "room": null, "city": null, "category": null, "description": null, "money_question": null}
"day" is "today" or "yesterday" only. Today's date is $todayText.

Sentence: $sentence
''';
}

/// Reads the model's reply and returns a command only when it is valid. Anything doubtful returns null,
/// so the rules take over and nothing is guessed.
VoiceCommand? parseModelReply(String raw, {required DateTime today}) {
  final start = raw.indexOf('{');
  final end = raw.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  final Object? decoded;
  try {
    decoded = jsonDecode(raw.substring(start, end + 1));
  } catch (_) {
    return null;
  }
  if (decoded is! Map) return null;
  if (decoded.keys.any((key) => key is! String)) return null;
  final fields = Map<String, dynamic>.from(decoded);

  final actionName = fields['action'];
  final action = VoiceAction.values
      .where((a) => a.name == actionName)
      .firstOrNull;
  if (action == null || action == VoiceAction.unknown) return null;

  String? text(String key) {
    final v = fields[key];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  int? whole(String key) {
    final v = fields[key];
    if (v is int) return v;
    if (v is num && v.isFinite && v == v.roundToDouble()) return v.toInt();
    return null;
  }

  final rawDay = fields['day'];
  if (rawDay != null && rawDay != 'today' && rawDay != 'yesterday') return null;
  final day = switch (text('day')) {
    'today' => DateTime(today.year, today.month, today.day),
    'yesterday' => DateTime(today.year, today.month, today.day - 1),
    _ => null,
  };

  if (action == VoiceAction.openScreen) {
    final route = text('route');
    final screen = appScreens.where((s) => s.$2 == route).firstOrNull;
    if (screen == null) return null;
    return VoiceCommand(
      action: action,
      route: screen.$2,
      screenLabel: screen.$1,
    );
  }

  final rupees = fields['amount_rupees'];
  if (rupees != null &&
      (rupees is! num ||
          !rupees.isFinite ||
          rupees <= 0 ||
          rupees > 1000000000)) {
    return null;
  }
  final paise = rupees is num ? (rupees * 100).round() : null;
  if (rupees is num && ((rupees * 100) - paise!).abs() > 0.0001) return null;
  final question = MoneyQuestion.values
      .where((q) => q.name == text('money_question'))
      .firstOrNull;
  if (action == VoiceAction.moneyQuery && question == null) return null;

  return VoiceCommand(
    action: action,
    customerText: text('customer'),
    cropText: text('crop'),
    fieldText: text('field'),
    bags: whole('bags'),
    amountPaise: paise,
    day: day,
    sharing: whole('sharing'),
    roomNumber: text('room'),
    cityText: text('city'),
    category: text('category'),
    description: text('description'),
    moneyQuestion: question,
  );
}

/// The model adapter: asks the local engine, then checks the reply. Plugs into [understandVoice].
class LocalLlmAssistant implements AssistantModel {
  const LocalLlmAssistant(this.llm);

  final LocalLlm llm;

  @override
  Future<bool> available() => llm.ready();

  @override
  Future<VoiceCommand?> understand(String text, DateTime today) async {
    final reply = await llm.complete(buildAssistantPrompt(text, today));
    return parseModelReply(reply, today: today);
  }
}
