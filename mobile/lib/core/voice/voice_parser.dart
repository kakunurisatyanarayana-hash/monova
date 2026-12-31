/// Turns a spoken or typed sentence (English, Hindi, Telugu or a mix) into a [VoiceCommand].
/// Pure Dart: no speech, storage or Flutter code, so every phrase can be tested with plain text.
/// Anything important that is not clearly stated is left null and listed in [VoiceCommand.missing].
/// Money is in paise, weights in bags, dates are day-only.

library;

import 'app_screens.dart';
import 'voice_world.dart';
import 'party_terms.dart';
import '../ocr_text.dart';

enum VoiceAction {
  addBags,
  advance,
  rentPayment,
  pendingQuery,
  vacancyQuery,
  harvestQuery,
  openScreen,
  addSpending,
  addIncome,
  moneyQuery,
  /// Adds a bill to a customer's credit account (what the customer owes the user). Never creates an account.
  addCustomerBill,
  /// Asks what a customer owes in total ("Ravi total bill how much"). Answers only; nothing is saved.
  customerBalance,
  /// Asks who is in a room ("who is in room 3"). Answers only; nothing is saved.
  roomOccupants,
  /// Asks for the festivals of this month, or the next 60 days. Answers only.
  festivalQuery,
  /// Asks the current time in a city or country ("time in New York"). Answers only.
  worldTimeQuery,
  unknown,
}

/// Which money figure a [VoiceAction.moneyQuery] asks for.
enum MoneyQuestion { spent, income, left }

class VoiceCommand {
  const VoiceCommand({
    required this.action,
    this.customerText,
    this.cropText,
    this.fieldText,
    this.bags,
    this.amountPaise,
    this.day,
    this.sharing,
    this.roomNumber,
    this.cityText,
    this.monthOnly = false,
    this.route,
    this.screenLabel,
    this.category,
    this.description,
    this.moneyQuestion,
    this.needsLedgerClarification = false,
  });

  final VoiceAction action;
  final bool needsLedgerClarification;

  /// For [VoiceAction.openScreen]: the app route to open, for example /property.
  final String? route;

  /// For [VoiceAction.openScreen]: the name of the screen, for the reply.
  final String? screenLabel;

  /// For [VoiceAction.addSpending] and [VoiceAction.addIncome]: one of the app's entry categories.
  final String? category;

  /// For the money adds: the words said that are not the amount, verb or category, for example "medicine".
  final String? description;

  /// For [VoiceAction.moneyQuery]: which figure is asked for.
  final MoneyQuestion? moneyQuestion;

  /// The name as said, before matching against saved customers or tenants.
  final String? customerText;
  final String? cropText;
  final String? fieldText;
  final int? bags;
  final int? amountPaise;

  /// The day the user named ("today" or "yesterday"). Null when no day was said.
  final DateTime? day;

  /// Beds per room for a vacancy question, for example 3 for "3 sharing".
  final int? sharing;

  /// For [VoiceAction.roomOccupants]: the room number as said, for example "3" or "G2".
  final String? roomNumber;

  /// For [VoiceAction.worldTimeQuery]: the city or country as the answer names it, for example "New York".
  final String? cityText;

  /// For [VoiceAction.festivalQuery]: true for "this month", false for the next 60 days.
  final bool monthOnly;

  /// Stable diagnostic/test payload. Currency uses integer paise; absent fields
  /// are omitted. This is the local command format, not a cloud function call.
  Map<String, Object> toJson() => {
    'action': action.name,
    if (route != null) 'route': route!,
    if (customerText != null) 'customer': customerText!,
    if (cropText != null) 'crop': cropText!,
    if (fieldText != null) 'field': fieldText!,
    if (bags != null) 'bags': bags!,
    if (amountPaise != null) 'amount_paise': amountPaise!,
    if (day != null)
      'day':
          '${day!.year}-${day!.month.toString().padLeft(2, '0')}-${day!.day.toString().padLeft(2, '0')}',
    if (sharing != null) 'sharing': sharing!,
    if (category != null) 'category': category!,
    if (description != null) 'description': description!,
    if (moneyQuestion != null) 'money_question': moneyQuestion!.name,
  };

  /// Things still needed before this action can be previewed. Empty when ready.
  List<String> get missing {
    final out = <String>[];
    switch (action) {
      case VoiceAction.addBags:
        if (customerText == null) out.add('customer');
        if (fieldText == null) out.add('field');
        if (cropText == null) out.add('crop');
        if (bags == null || bags! <= 0) out.add('bags');
        if (day == null) out.add('day');
      case VoiceAction.advance:
      case VoiceAction.rentPayment:
        if (customerText == null) out.add('customer');
        if (amountPaise == null || amountPaise! <= 0) out.add('amount');
        if (day == null) out.add('day');
      case VoiceAction.pendingQuery:
        if (customerText == null) out.add('customer');
      case VoiceAction.addSpending:
      case VoiceAction.addIncome:
        if (amountPaise == null || amountPaise! <= 0) out.add('amount');
      case VoiceAction.addCustomerBill:
        if (customerText == null) out.add('customer');
        if (amountPaise == null || amountPaise! <= 0) out.add('amount');
      case VoiceAction.customerBalance:
        if (customerText == null) out.add('customer');
      case VoiceAction.harvestQuery:
        if (day == null) out.add('day');
      case VoiceAction.roomOccupants:
        if (roomNumber == null) out.add('room');
      case VoiceAction.festivalQuery:
      case VoiceAction.worldTimeQuery:
        break;
      case VoiceAction.vacancyQuery:
      case VoiceAction.openScreen:
      case VoiceAction.moneyQuery:
      case VoiceAction.unknown:
        break;
    }
    return out;
  }
}

const _numberWords = <String, int>{
  // English
  'zero': 0, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, 'seven': 7, 'eight': 8,
  'nine': 9, 'ten': 10, 'eleven': 11, 'twelve': 12, 'thirteen': 13, 'fourteen': 14, 'fifteen': 15,
  'sixteen': 16, 'seventeen': 17, 'eighteen': 18, 'nineteen': 19, 'twenty': 20, 'thirty': 30,
  'forty': 40, 'fifty': 50, 'sixty': 60, 'seventy': 70, 'eighty': 80, 'ninety': 90,
  'hundred': 100, 'thousand': 1000, 'lakh': 100000, 'lakhs': 100000,
  'లక్ష': 100000, 'లక్షలు': 100000, 'लाख': 100000,
  // Hindi (romanised)
  'ek': 1, 'do': 2, 'teen': 3, 'char': 4, 'paanch': 5, 'panch': 5, 'chhe': 6, 'che': 6, 'saat': 7,
  'aath': 8, 'nau': 9, 'das': 10, 'bees': 20, 'pachas': 50, 'sau': 100, 'hazaar': 1000, 'hazar': 1000,
  // Telugu (romanised)
  'okati': 1, 'rendu': 2, 'moodu': 3, 'naalugu': 4, 'aidu': 5, 'aaru': 6, 'edu': 7, 'enimidi': 8,
  'tommidi': 9, 'padi': 10, 'iravai': 20, 'yabai': 50, 'vanda': 100, 'vandu': 100, 'veyyi': 1000,
  // Telugu script
  'ఒకటి': 1, 'రెండు': 2, 'మూడు': 3, 'నాలుగు': 4, 'ఐదు': 5, 'ఆరు': 6, 'ఏడు': 7, 'ఎనిమిది': 8,
  'తొమ్మిది': 9, 'పది': 10, 'ఇరవై': 20, 'యాభై': 50, 'వంద': 100, 'వెయ్యి': 1000,
  // Hindi script
  'एक': 1, 'दो': 2, 'तीन': 3, 'चार': 4, 'पांच': 5, 'पाँच': 5, 'छह': 6, 'सात': 7, 'आठ': 8, 'नौ': 9,
  'दस': 10, 'पचास': 50, 'सौ': 100, 'हज़ार': 1000, 'हजार': 1000,
};

const _bagWords = {
  'bag', 'bags', 'bori', 'boris', 'bore', 'bastha', 'basta', 'bastalu', 'basthalu',
  'బస్తా', 'బస్తాలు', 'బస్తాల', 'बोरी', 'बोरे', 'बोरियां',
};
const _advanceWords = {
  'advance', 'adv', 'అడ్వాన్స్', 'అడ్వాన్స', 'अग्रिम', 'एडवांस', 'ichanu', 'ichanam', 'ichi',
  'ichaanu', 'ichcha', 'ఇచ్చాను', 'ఇచ్చా', 'ఇచ్చాడు', 'diya', 'diye', 'paid', 'pay', 'paya',
  'చెల్లించాను', 'చెల్లించా', 'दिया', 'दिए', 'दे',
};
const _rentWords = {'rent', 'kiraya', 'kiraye', 'అద్దె', 'किराया', 'किराए'};
const _pendingWords = {
  'pending', 'balance', 'due', 'baki', 'baaki', 'bakaya', 'బాకీ', 'బాకి', 'బకాయి', 'బాకీలు',
  'बकाया', 'बाकी', 'udhaar', 'udhar',
};
const _questionWords = {'entha', 'enta', 'ఎంత', 'kitna', 'kitne', 'कितना', 'कितने', 'total'};
const _roomWords = {'room', 'rooms', 'గది', 'గదులు', 'कमरा', 'कमरे', 'कमरों'};
const _occupantWords = {'who', 'lives', 'living', 'live', 'stays', 'staying', 'occupant', 'occupants', 'occupied', 'ఎవరు', 'ఎవరున్నారు', 'ఉన్నారు', 'कौन', 'रहता', 'रहते', 'रहती', 'रहत'};
const _festivalWords = {'festival', 'festivals', 'festivel', 'festivels', 'పండుగ', 'పండుగలు', 'పండగ', 'పండుగలేంటి', 'त्योहार', 'त्यौहार', 'त्योहारों', 'त्यौहारों', 'पर्व', 'उत्सव'};
const _monthWords = {'month', 'nela', 'నెల', 'mahine', 'mahina', 'महीने', 'महीना', 'माह'};
const _timeWords = {'time', 'clock', 'samayam', 'సమయం', 'समय', 'టైమ్', 'टाइम', 'बजे'};
const _vacancyWords = {'vacancy', 'vacancies', 'vacant', 'vacan', 'khali', 'ఖాళీ', 'खाली', 'available'};
const _tripleWords = {'triple', 'త్రిబుల్', 'ట్రిపుల్'};
const _sharingWords = {'sharing', 'share', 'షేరింగ్', 'शेयरिंग'};
const _harvestWords = {'harvest', 'harvests', 'lot', 'lots', 'records', 'record', 'chupinchu', 'చూపించు', 'दिखाओ'};
const _yesterdayWords = {'yesterday', 'ninna', 'నిన్న', 'kal', 'कल'};
const _todayWords = {'today', 'ee', 'roju', 'ఈరోజు', 'ఈ', 'రోజు', 'aaj', 'आज', 'ivala'};
const _cropWords = {
  'paddy': 'Paddy', 'vari': 'Paddy', 'వరి': 'Paddy', 'dhan': 'Paddy', 'धान': 'Paddy',
  'cotton': 'Cotton', 'pathi': 'Cotton', 'పత్తి': 'Cotton', 'कपास': 'Cotton',
  'maize': 'Maize', 'mokkajonna': 'Maize', 'మొక్కజొన్న': 'Maize', 'मक्का': 'Maize',
  'chilli': 'Chilli', 'mirchi': 'Chilli', 'మిర్చి': 'Chilli', 'मिर्च': 'Chilli',
  'groundnut': 'Groundnut', 'verusenaga': 'Groundnut', 'వేరుశెనగ': 'Groundnut', 'मूंगफली': 'Groundnut',
  'turmeric': 'Turmeric', 'pasupu': 'Turmeric', 'పసుపు': 'Turmeric', 'हल्दी': 'Turmeric',
  'sugarcane': 'Sugarcane', 'cheruku': 'Sugarcane', 'చెరకు': 'Sugarcane', 'गन्ना': 'Sugarcane',
};
const _fieldWords = {'field', 'polam', 'పొలం', 'khet', 'खेत'};
const _stopWords = {
  'ki', 'ku', 'ko', 'ka', 'ke', 'ni', 'ne', 'lo', 'lu', 'to', 'for', 'add', 'cheyyi', 'cheyandi',
  'cheyu', 'cheyali', 'undi', 'customer', 'customerki', 'tenant', 'the', 'of', 'a', 'an', 'in',
  'cheyyandi', 'చేయి', 'కి', 'కు', 'ని', 'లో', 'లు', 'को', 'का', 'की', 'के', 'में', 'से', 'ने',
  'me', 'se', 'please', 'show', 'tell', 'is', 'how', 'much', 'many', 'sharing', 'share', 'mundu', 'paina',
  // Currency words: they say how much, they are not a name ("500 rupees Ravi advance" must not name "Rupees").
  ..._currencyWords, 'rupaiyan',
};

/// Splits text into lower-case words, keeping letters from any script.
/// Digit groups such as "1,500" or "1,00,000" (Indian grouping) stay one number, and "₹500" is "500".
List<String> voiceWords(String text) => [
  for (final w
      in _normaliseVoiceNumbers(text)
          .toLowerCase()
          .replaceAll(RegExp(r"['’]s\b"), '')
          .replaceAll(RegExp(r'\.(?!\d)'), ' ')
          .split(RegExp(r'[\s,;:!?()\[\]"\-/₹]+')))
    if (w.isNotEmpty) w,
];

final _currencyPattern = _currencyWords.map(RegExp.escape).join('|');
final _currencyAfter = RegExp(r'(\d)(' + _currencyPattern + r')(?![\p{L}\p{M}])',caseSensitive:false,unicode:true);
final _currencyBefore = RegExp(r'(?<![\p{L}\p{M}])(' + _currencyPattern + r')\.?\s*(?=\d)',caseSensitive:false,unicode:true);

String _normaliseVoiceNumbers(String text) => normalizeOcrText(text)
    .replaceAllMapped(_currencyAfter, (m) => m[1]! + ' ' + m[2]!)
    .replaceAllMapped(_currencyBefore, (m) => m[1]! + ' ')
    .replaceAllMapped(
      RegExp(
        r'(?<![\d,])(?:\d{1,3}(?:,\d{3})+|\d{1,2}(?:,\d{2})*,\d{3})(?![\d,])',
      ),
      (m) => m.group(0)!.replaceAll(',', ''),
    );

/// Reads a number from digits or spoken words. Handles "five thousand", "two hundred fifty" and "aidu vanda".
/// Returns null when the words contain no number.
int? readNumber(List<String> words) {
  var total = 0;
  var current = 0;
  var seen = false;
  for (final w in words) {
    final digits = int.tryParse(w.replaceAll(',', ''));
    if (digits != null) {
      current += digits;
      seen = true;
      continue;
    }
    final v = _numberWords[w];
    if (v == null) continue;
    seen = true;
    if (v == 100) {
      current = (current == 0 ? 1 : current) * 100;
    } else if (v == 1000 || v == 100000) {
      total += (current == 0 ? 1 : current) * v;
      current = 0;
    } else {
      current += v;
    }
  }
  return seen ? total + current : null;
}

/// Invalid financial notation must not be reinterpreted by an optional model.
bool hasInvalidVoiceNumbers(String text) => RegExp(
  r'(?<!\d)-\s*\d|\d*\.\d{3,}|\d,\d|\b(?:minus|negative)\b|మైనస్|माइनस',
  caseSensitive: false,
).hasMatch(_normaliseVoiceNumbers(text));

/// Parses one sentence into a command. Words are matched in all three languages.
VoiceCommand parseVoice(String text, {DateTime? today}) {
  text = _normaliseVoiceNumbers(text);
  if (hasInvalidVoiceNumbers(text))
    return const VoiceCommand(action: VoiceAction.unknown);
  final words = voiceWords(text);
  final now = today ?? DateTime.now();
  final todayDay = DateTime(now.year, now.month, now.day);

  DateTime? day;
  if (words.any(_yesterdayWords.contains)) {
    day = todayDay.subtract(const Duration(days: 1));
  } else if (words.any(_todayWords.contains)) {
    day = todayDay;
  }

  final hasBags = words.any(_bagWords.contains);
  final hasAdvance = words.any(_advanceWords.contains);
  final hasRent = words.any(_rentWords.contains);
  final hasVacancy = words.any(_vacancyWords.contains);
  final hasPending = words.any(_pendingWords.contains);
  final hasQuestion = words.any(_questionWords.contains);
  final hasHarvest = words.any(_harvestWords.contains);
  final hasTriple = words.any(_tripleWords.contains);
  final hasSharing = words.any(_sharingWords.contains);

  // Which words are names, numbers and keywords. Whatever is left over is the name.
  final crop = _firstCrop(words);
  final field = _fieldName(words);
  final bags = _numberNear(words, _bagWords);
  final amount = _amountRupees(words);

  final leftover = <String>[];
  var fieldSkipped = false;
  for (var i = 0; i < words.length; i++) {
    final w = words[i];
    if (_isKeyword(w) || _numberWords.containsKey(w) || int.tryParse(w) != null)
      continue;
    if (_stopWords.contains(w)) continue;
    // Skip the field's own word once, so a field named like the customer still leaves the customer's name.
    if (field != null && !fieldSkipped && w == field) {
      fieldSkipped = true;
      continue;
    }
    leftover.add(w);
  }
  final name = leftover.isEmpty ? null : _titleCase(leftover.first);

  // Festivals and the time in a city answer by themselves, unless the user says "open".
  final askedOpen = words.any(_openWords.contains);
  if (!askedOpen && words.any(_festivalWords.contains)) {
    return VoiceCommand(
      action: VoiceAction.festivalQuery,
      monthOnly: words.any(_monthWords.contains),
    );
  }
  if (!askedOpen && words.any(_timeWords.contains)) {
    final city = cityZoneFor(words.join(' '));
    if (city != null) {
      return VoiceCommand(action: VoiceAction.worldTimeQuery, cityText: city.label);
    }
  }

  // "Open rooms", "kholo rooms", or a bare screen name such as "rooms": go to that screen.
  final screen = findAppScreen(words);
  final hasOtherAction =
      hasVacancy ||
      hasBags ||
      hasAdvance ||
      hasRent ||
      hasPending ||
      hasHarvest;
  // An "open" word names a screen even when the screen name holds a keyword ("open rent due"), unless it asks a vacancy or harvest question.
  final openSaid =
      words.any(_openWords.contains) &&
      !(hasVacancy || hasBags || hasAdvance || hasHarvest);
  if (screen != null && (openSaid || (!hasOtherAction && words.length <= 2))) {
    return VoiceCommand(
      action: VoiceAction.openScreen,
      route: screen.$2,
      screenLabel: screen.$1,
    );
  }

  // "Who is in room 3" the room number is the number said with the room word.
  final hasRoom = words.any(_roomWords.contains);
  final hasOccupant = words.any(_occupantWords.contains);
  if (hasRoom && hasOccupant) {
    // The room's name is the first word with a digit ("3", "g2", "301") or a number word ("three").
    final token = words.where((w) => RegExp(r'\d').hasMatch(w) || _numberWords.containsKey(w)).firstOrNull;
    final number = token == null ? null : (_numberWords[token]?.toString() ?? token);
    return VoiceCommand(action: VoiceAction.roomOccupants, roomNumber: number);
  }

  if (hasVacancy) {
    int? beds;
    if (hasTriple) beds = 3;
    if (beds == null && hasSharing)
      beds = readNumber(
        words
            .where(
              (w) => int.tryParse(w) != null || _numberWords.containsKey(w),
            )
            .toList(),
      );
    return VoiceCommand(
      action: VoiceAction.vacancyQuery,
      sharing: beds ?? (hasTriple ? 3 : null),
    );
  }

  // Money in or out of the Finance entries. Checked before rent and advance, so "got 5000 from rent income" is income.
  final moneyWords = voiceWords(_expandThousands(text));
  // Keep compound verbs together across script boundaries.
  if (moneyWords.any(voiceCustomerTerms.contains)) {
    for (final phrase in voiceAddTerms.where((term) => term.contains(' '))) {
      final parts = phrase.split(' ');
      for (var i = 0; i + parts.length <= moneyWords.length; i++) {
        if (moneyWords.sublist(i, i + parts.length).join(' ') == phrase) {
          moneyWords.replaceRange(i, i + parts.length, [phrase]);
          break;
        }
      }
    }
  }
  final moneyAmount = _amountRupees(moneyWords);
  // An explicit party and an amount must not fall through to a personal
  // expense when the recognizer loses the verb. Keep the payee separate.
  if (moneyAmount != null && !hasBags && !hasRent &&
      (moneyWords.any(voiceCustomerTerms.contains) || moneyWords.any(voiceSupplierTerms.contains))) {
    const clarify = VoiceCommand(action: VoiceAction.unknown, needsLedgerClarification: true);
    if (hasAdvance || moneyWords.any(voiceSupplierTerms.contains) ||
        moneyWords.where((word) => num.tryParse(word) != null).length > 1 ||
        _moneyFlow(moneyWords) != null ||
        moneyWords.any(const {'paid', 'pay', 'payment', 'refund', 'remove', 'delete', 'cancel', 'from'}.contains)) {
      return clarify;
    }
    if (!moneyWords.any(_customerAddWords.contains)) {
      final to = moneyWords.indexOf('to');
      if (to < 1 || to == moneyWords.length - 1) return clarify;
      final prefix = moneyWords.take(to);
      if (!prefix.every((w) => _isNumberWord(w) || _moneyFiller.contains(w))) return clarify;
      final recipient = moneyWords.sublist(to + 1);
      final customer = _customerName(recipient);
      if (customer == null || recipient.any(_isNumberWord)) return clarify;
      return VoiceCommand(action: VoiceAction.addCustomerBill,
        customerText: customer, amountPaise: moneyAmount, day: day);
    }
  }
  if (!hasBags) {
    final flow = _moneyFlow(moneyWords);
    if (flow != null && moneyAmount != null) {
      return _moneyCommand(flow, moneyWords, moneyAmount, day);
    }
    if (moneyAmount == null) {
      final question = _moneyQuestion(moneyWords);
      if (question != null)
        return VoiceCommand(
          action: VoiceAction.moneyQuery,
          moneyQuestion: question,
        );
    }
  }

  // "Kalpana total bill how much" / "కల్పన టోటల్ బిల్ ఎంతయింది": the customer's total owed. No amount is said.
  if (moneyAmount == null &&
      !hasBags &&
      !hasPending &&
      moneyWords.any(_balanceWords.contains)) {
    final customer = _customerName(moneyWords);
    if (customer != null) {
      return VoiceCommand(
        action: VoiceAction.customerBalance,
        customerText: customer,
      );
    }
  }

  if (hasRent) {
    return VoiceCommand(
      action: VoiceAction.rentPayment,
      customerText: name,
      amountPaise: amount,
      day: day,
    );
  }
  if (hasBags) {
    return VoiceCommand(
      action: VoiceAction.addBags,
      customerText: name,
      fieldText: field == null ? null : _titleCase(field),
      cropText: crop,
      bags: bags,
      day: day,
    );
  }
  if (hasAdvance && amount != null) {
    return VoiceCommand(
      action: VoiceAction.advance,
      customerText: name,
      amountPaise: amount,
      day: day,
    );
  }
  if (hasPending || (hasQuestion && name != null)) {
    return VoiceCommand(action: VoiceAction.pendingQuery, customerText: name);
  }
  if (hasHarvest) {
    return VoiceCommand(action: VoiceAction.harvestQuery, day: day);
  }
  // "Satyanarayana ki 500 add": a bill added to a customer's credit account. Checked before the bare-amount spending rule,
  // so a currency word ("Satyanarayana 500 rupees add") still adds to the customer and does not become spending.
  if (moneyAmount != null && moneyWords.any(_customerAddWords.contains)) {
    if (hasAdvance || moneyWords.any(voiceSupplierTerms.contains) ||
        moneyWords.where((word) => num.tryParse(word) != null).length > 1) {
      return const VoiceCommand(action: VoiceAction.unknown);
    }
    final customer = _customerName(moneyWords);
    if (customer != null || moneyWords.any(voiceCustomerTerms.contains)) {
      return VoiceCommand(
        action: VoiceAction.addCustomerBill,
        customerText: customer,
        amountPaise: moneyAmount,
        day: day,
      );
    }
    // The recognizer may drop a name at the start of a spoken bill.
    // Never reinterpret an incomplete add command as personal spending.
    return const VoiceCommand(
      action: VoiceAction.unknown,
      needsLedgerClarification: true,
    );
  }
  // Speech recognition can drop both the customer and action. A currency
  // amount alone is insufficient evidence for a personal expense.
  if (moneyAmount != null && moneyWords.every((word) =>
      _currencyWords.contains(word) || num.tryParse(word) != null)) {
    return const VoiceCommand(
      action: VoiceAction.unknown,
      needsLedgerClarification: true,
    );
  }
  // A category or description provides context ("food 500", "₹500 medicine").
  if (!hasBags && moneyAmount != null) {
    final hasCurrency =
        text.contains('₹') || moneyWords.any(_currencyWords.contains);
    if (hasCurrency ||
        _categoryFor(moneyWords, _spendingCategoryWords) != null) {
      return _moneyCommand(_Flow.spending, moneyWords, moneyAmount, day);
    }
  }
  return const VoiceCommand(action: VoiceAction.unknown);
}

enum _Flow { income, spending }

/// Words that ask to add to a customer's credit bill: English, Hindi and Telugu (romanised and script).
final _customerAddWords = {
  ...voiceAddTerms.where((verb) => verb != 'new' && verb != 'create'),
  'చేయండి', 'करो', 'ऐड', 'जोडो', 'more', 'owes', 'cheyandi', 'cheyu', 'cheyali', 'cheyyandi', 'likho', 'pettu',
  'pettandi', 'ichhi', 'యాడ్', 'చెయ్', 'చేయ్', 'చెయ్యి', 'చేయి', 'ఇచ్చి', 'పెట్టు', 'పెట్టండి', 'लिखो',
};

/// Words around a customer's name in an add-to-account sentence. They are never part of the name.
const _customerNoiseWords = {
  ...voiceCustomerTerms, 'కస్టమర్‌కి', 'కస్టమర్కి', 'customerku', 'customerko',
  'khate', 'khaate', 'khata', 'mein', 'account', 'khatalo', 'ఖాతా', 'ఖాతాలో', 'खाते', 'खाता', 'में', 'ke', 'ki',
};

/// Words that ask for a customer's total owed: English, Hindi, Telugu (romanised and script). Never part of a name.
const _balanceWords = {
  'total', 'totals', 'balance', 'bill', 'bills', 'owes', 'owe', 'baki', 'baaki', 'bakaya', 'outstanding',
  'టోటల్', 'బిల్', 'బిల్లు', 'బాకీ', 'బకాయి', 'బాకీలు', 'ఎంతయింది', 'ఎంతైంది', 'ఎంత',
  'बिल', 'बकाया', 'बाकी', 'कुल', 'कितना', 'कितने',
};

/// Name endings that join a name to "to": "satyanarayanaki", "సత్యనారాయణకి". Only a stripped name of 3+ letters is used.
const _nameSuffixes = ['ki', 'ku', 'ko', 'ke', 'కి', 'కు'];

/// The customer's name in an add-to-account sentence: the words left after amounts, keywords and linking words.
/// Null when no name is left.
String? _customerName(List<String> words) {
  final parts = <String>[];
  for (final w in words) {
    if (_isNumberWord(w) || _isKeyword(w)) continue;
    if (_stopWords.contains(w) || _customerAddWords.contains(w) || _customerNoiseWords.contains(w)) continue;
    if (_balanceWords.contains(w)) continue;
    parts.add(_stripNameSuffix(w));
  }
  return parts.isEmpty ? null : parts.map(_titleCase).join(' ');
}

String _stripNameSuffix(String w) {
  for (final s in _nameSuffixes) {
    if (w.endsWith(s) && w.length - s.length >= 3) return w.substring(0, w.length - s.length);
  }
  return w;
}

/// Money words, English, Hindi and Telugu (romanised and script). Spending and income verbs decide the kind of entry.
const _spendWords = {
  'spent', 'spend', 'spending', 'spends', 'expense', 'expenses', 'bought', 'buy', 'gave',
  'kharcha', 'kharch', 'kharid', 'kharida', 'kharidaa',
  'ఖర్చు', 'ఖర్చయింది', 'खर्च', 'खर्चा', 'खरीदा', 'खरीदी',
};
const _incomeWords = {
  'received', 'receive', 'got', 'earned', 'earn', 'salary', 'income', 'came', 'aaya', 'mila', 'mile',
  'vachindi', 'జీతం', 'వచ్చింది', 'ఆదాయం', 'సంపాదన', 'आय', 'आमदनी', 'वेतन', 'तनख्वाह', 'मिला', 'मिले',
};
const _leftWords = {'left', 'remaining', 'savings', 'saved', 'bachat', 'మిగిలింది', 'बचत', 'बचा'};
const _currencyWords = {
  'రుపీస్', 'రూపీస్', 'రూపిస్', 'రుపిస్', 'రుపాయలు',
  'rupees', 'rupee', 'rs', 'rupaye', 'rupaya', 'rupayalu', 'inr', 'ru', 'రూపాయలు', 'రూపాయి', 'రూ',
  'रुपये', 'रुपए', 'रुपया', 'रु', 'रू',
};

/// Entry categories, matched by the spoken word. Spending keys go to the spending categories of the entries screen.
const _spendingCategoryWords = <String, String>{
  'food': 'Food', 'lunch': 'Food', 'dinner': 'Food', 'breakfast': 'Food', 'hotel': 'Food', 'khana': 'Food',
  'bhojanam': 'Food', 'bhojan': 'Food', 'tiffin': 'Food', 'తిండి': 'Food', 'भोजन': 'Food', 'खाना': 'Food',
  'groceries': 'Groceries', 'grocery': 'Groceries', 'ration': 'Groceries', 'kirana': 'Groceries',
  'sabzi': 'Groceries', 'vegetables': 'Groceries', 'కిరాణా': 'Groceries', 'राशन': 'Groceries',
  'shopping': 'Shopping', 'clothes': 'Shopping', 'clothing': 'Shopping', 'shoes': 'Shopping',
  'transport': 'Transport', 'petrol': 'Transport', 'diesel': 'Transport', 'fuel': 'Transport', 'bus': 'Transport',
  'auto': 'Transport', 'taxi': 'Transport', 'cab': 'Transport', 'train': 'Transport', 'travel': 'Transport',
  'పెట్రోల్': 'Transport', 'पेट्रोल': 'Transport',
  'healthcare': 'Healthcare', 'health': 'Healthcare', 'medicine': 'Healthcare', 'medicines': 'Healthcare',
  'medical': 'Healthcare', 'doctor': 'Healthcare', 'hospital': 'Healthcare', 'clinic': 'Healthcare',
  'pharmacy': 'Healthcare', 'dawai': 'Healthcare', 'dawa': 'Healthcare', 'మందులు': 'Healthcare', 'दवा': 'Healthcare',
  'दवाई': 'Healthcare', 'మందు': 'Healthcare',
  'education': 'Education', 'school': 'Education', 'college': 'Education', 'fees': 'Education', 'fee': 'Education',
  'tuition': 'Education', 'books': 'Education', 'book': 'Education', 'course': 'Education',
  'utilities': 'Utilities', 'electricity': 'Utilities', 'bijli': 'Utilities', 'water': 'Utilities',
  'bill': 'Utilities', 'bills': 'Utilities', 'recharge': 'Utilities', 'internet': 'Utilities', 'gas': 'Utilities',
  'housing': 'Housing', 'house': 'Housing', 'society': 'Housing', 'maintenance': 'Housing',
  'farming': 'Farming', 'farm': 'Farming', 'fertilizer': 'Farming', 'fertiliser': 'Farming', 'fertilizers': 'Farming',
  'seeds': 'Farming', 'seed': 'Farming', 'pesticide': 'Farming', 'pesticides': 'Farming', 'urea': 'Farming',
  'tractor': 'Farming', 'labour': 'Farming', 'labor': 'Farming', 'ఎరువులు': 'Farming', 'खाद': 'Farming',
  'business': 'Business', 'office': 'Business', 'stationery': 'Business',
  'entertainment': 'Entertainment', 'movie': 'Entertainment', 'movies': 'Entertainment', 'cinema': 'Entertainment',
  'party': 'Entertainment', 'trip': 'Entertainment', 'outing': 'Entertainment',
};
const _incomeCategoryWords = <String, String>{
  'salary': 'Salary', 'wages': 'Salary', 'wage': 'Salary', 'jeetham': 'Salary', 'జీతం': 'Salary', 'वेतन': 'Salary',
  'tankhwah': 'Salary', 'तनख्वाह': 'Salary',
  'business': 'Business income', 'sales': 'Business income', 'sale': 'Business income',
  'freelance': 'Freelance income', 'freelancing': 'Freelance income', 'client': 'Freelance income',
  'project': 'Freelance income', 'consulting': 'Freelance income',
  'rent': 'Rental income', 'rental': 'Rental income', 'rented': 'Rental income',
};

/// Words that are not the description: money verbs, currency, days, question words and small linking words.
const _moneyFiller = {
  'spent', 'spend', 'spending', 'spends', 'expense', 'expenses', 'bought', 'buy', 'gave', 'paid', 'pay',
  'received', 'receive', 'got', 'earned', 'earn', 'came', 'in', 'on', 'for', 'from', 'at', 'to', 'of', 'a', 'an',
  'the', 'my', 'i', 'did', 'do', 'how', 'much', 'what', 'is', 'this', 'month', 'me', 'k',
  'kharcha', 'kharch', 'kharid', 'kharidi', 'ఖర్చు', 'खर्च', 'खरीदा', 'आय', 'आमदनी', 'ఆదాయం',
  'మిగిలింది', 'बचत', 'बचा',
  ..._currencyWords,
};

/// Turns "2k" into "2000" so it reads as money. Other text is unchanged.
String _expandThousands(String text) => text.replaceAllMapped(RegExp(r'(\d+)\s*k\b', caseSensitive: false), (m) {
      final n = int.tryParse(m[1]!);
      return n == null ? m[0]! : '${n * 1000}';
    });

/// Income or spending, from the first verb in the words. "paid" counts as spending only with "for" or "on" after it.
_Flow? _moneyFlow(List<String> words) {
  for (var i = 0; i < words.length; i++) {
    final w = words[i];
    if (_incomeWords.contains(w)) return _Flow.income;
    if (_spendWords.contains(w)) return _Flow.spending;
    if (w == 'paid') {
      // Skip the amount: "paid 300 for petrol".
      var j = i + 1;
      while (j < words.length && _isNumberWord(words[j])) {
        j++;
      }
      if (j < words.length && (words[j] == 'for' || words[j] == 'on')) return _Flow.spending;
    }
  }
  return null;
}

/// The question asked about money, or null when no money word is said.
MoneyQuestion? _moneyQuestion(List<String> words) {
  if (words.any(_leftWords.contains)) return MoneyQuestion.left;
  if (words.any(_spendWords.contains)) return MoneyQuestion.spent;
  if (words.any(_incomeWords.contains)) return MoneyQuestion.income;
  return null;
}

String? _categoryFor(List<String> words, Map<String, String> keys) {
  for (final w in words) {
    final c = keys[w];
    if (c != null) return c;
  }
  return null;
}

VoiceCommand _moneyCommand(_Flow flow, List<String> words, int paise, DateTime? day) {
  final income = flow == _Flow.income;
  final category = income
      ? (_categoryFor(words, _incomeCategoryWords) ?? 'Other income')
      : (_categoryFor(words, _spendingCategoryWords) ?? 'Other');
  final kept = [
    for (final w in words)
      if (!_moneyFiller.contains(w) && !_isNumberWord(w) && !_todayWords.contains(w) && !_yesterdayWords.contains(w)) w,
  ];
  return VoiceCommand(
    action: income ? VoiceAction.addIncome : VoiceAction.addSpending,
    amountPaise: paise,
    day: day,
    category: category,
    description: kept.isEmpty ? null : _titleCase(kept.join(' ')),
  );
}

bool _isNumberWord(String w) =>
    (num.tryParse(w)?.isFinite ?? false) || _numberWords.containsKey(w);

/// Words that ask to open something: English, Hindi and Telugu.
const _openWords = {
  'open', 'kholo', 'khol', 'kholu', 'kholi', 'goto', 'go', 'take', 'chupu', 'chupinchu',
  'తెరువు', 'తెరవు', 'తెరు', 'खोलो', 'खोल', 'दिखाओ', 'जाओ',
};

bool _isKeyword(String w) =>
    _bagWords.contains(w) ||
    _advanceWords.contains(w) ||
    _rentWords.contains(w) ||
    _pendingWords.contains(w) ||
    _questionWords.contains(w) ||
    _vacancyWords.contains(w) ||
    _tripleWords.contains(w) ||
    _sharingWords.contains(w) ||
    _harvestWords.contains(w) ||
    _yesterdayWords.contains(w) ||
    _todayWords.contains(w) ||
    _cropWords.containsKey(w) ||
    _fieldWords.contains(w);

String? _firstCrop(List<String> words) {
  for (final w in words) {
    final c = _cropWords[w];
    if (c != null) return c;
  }
  return null;
}

/// The word right after a field keyword ("field Ravi") or right before it ("Ravi field").
String? _fieldName(List<String> words) {
  for (var i = 0; i < words.length; i++) {
    if (!_fieldWords.contains(words[i])) continue;
    if (i + 1 < words.length && !_isKeyword(words[i + 1])) return words[i + 1];
    if (i - 1 >= 0 && !_isKeyword(words[i - 1])) return words[i - 1];
  }
  return null;
}

/// The number that sits next to a bag word ("50 bags", "bags 50", "aidu bastalu").
int? _numberNear(List<String> words, Set<String> keys) {
  for (var i = 0; i < words.length; i++) {
    if (!keys.contains(words[i])) continue;
    final before = _numberBefore(words, i);
    if (before != null) return before;
    final after = _numberAfter(words, i);
    if (after != null) return after;
  }
  return null;
}

int? _numberBefore(List<String> words, int at) {
  final run = <String>[];
  for (var i = at - 1; i >= 0; i--) {
    final w = words[i];
    if (int.tryParse(w) != null || _numberWords.containsKey(w)) {
      run.insert(0, w);
    } else {
      break;
    }
  }
  return run.isEmpty ? null : readNumber(run);
}

int? _numberAfter(List<String> words, int at) {
  final run = <String>[];
  for (var i = at + 1; i < words.length; i++) {
    final w = words[i];
    if (int.tryParse(w) != null || _numberWords.containsKey(w)) {
      run.add(w);
    } else {
      break;
    }
  }
  return run.isEmpty ? null : readNumber(run);
}

/// The money amount in paise. Takes the number that is not a bag count, with "thousand" and "lakh" handled.
int? _amountRupees(List<String> words) {
  final numbers = <int>[];
  var i = 0;
  while (i < words.length) {
    final w = words[i];
    if (RegExp(r'^(?:\d+)?\.\d{1,2}$').hasMatch(w)) {
      final value = double.tryParse(w);
      if (value != null &&
          value.isFinite &&
          !(i + 1 < words.length && _bagWords.contains(words[i + 1])))
        numbers.add((value * 100).round());
      i++;
      continue;
    }
    if (int.tryParse(w) != null || _numberWords.containsKey(w)) {
      final run = <String>[];
      var j = i;
      while (j < words.length &&
          (int.tryParse(words[j]) != null ||
              _numberWords.containsKey(words[j]))) {
        run.add(words[j]);
        j++;
      }
      // A number directly before a bag word is a bag count, not money.
      final isBagCount = j < words.length && _bagWords.contains(words[j]);
      if (!isBagCount) {
        final value = readNumber(run);
        if (value != null) numbers.add(value * 100);
      }
      i = j;
    } else {
      i++;
    }
  }
  if (numbers.isEmpty) return null;
  return numbers.last;
}

String _titleCase(String w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1);
