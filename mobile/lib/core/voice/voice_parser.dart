/// Turns a spoken or typed sentence (English, Hindi, Telugu or a mix) into a [VoiceCommand].
/// Pure Dart: no speech, storage or Flutter code, so every phrase can be tested with plain text.
/// Anything important that is not clearly stated is left null and listed in [VoiceCommand.missing].
/// Money is in paise, weights in bags, dates are day-only.

library;

import 'app_screens.dart';

enum VoiceAction { addBags, advance, rentPayment, pendingQuery, vacancyQuery, harvestQuery, openScreen, unknown }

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
    this.route,
    this.screenLabel,
  });

  final VoiceAction action;

  /// For [VoiceAction.openScreen]: the app route to open, for example /property.
  final String? route;

  /// For [VoiceAction.openScreen]: the name of the screen, for the reply.
  final String? screenLabel;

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
      case VoiceAction.harvestQuery:
      case VoiceAction.vacancyQuery:
      case VoiceAction.openScreen:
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
};

/// Splits text into lower-case words, keeping letters from any script.
List<String> voiceWords(String text) => [
      for (final w in text
          .toLowerCase()
          .replaceAll(RegExp(r"['’]s\b"), '')
          .split(RegExp(r'[\s,.;:!?()\[\]"\-/]+')))
        if (w.isNotEmpty) w,
    ];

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

/// Parses one sentence into a command. Words are matched in all three languages.
VoiceCommand parseVoice(String text, {DateTime? today}) {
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
    if (_isKeyword(w) || _numberWords.containsKey(w) || int.tryParse(w) != null) continue;
    if (_stopWords.contains(w)) continue;
    // Skip the field's own word once, so a field named like the customer still leaves the customer's name.
    if (field != null && !fieldSkipped && w == field) {
      fieldSkipped = true;
      continue;
    }
    leftover.add(w);
  }
  final name = leftover.isEmpty ? null : _titleCase(leftover.first);

  // "Open rooms", "kholo rooms", or a bare screen name such as "rooms": go to that screen.
  final screen = findAppScreen(words);
  final hasOtherAction = hasVacancy || hasBags || hasAdvance || hasRent || hasPending || hasHarvest;
  if (screen != null && !hasOtherAction && (words.any(_openWords.contains) || words.length <= 2)) {
    return VoiceCommand(action: VoiceAction.openScreen, route: screen.$2, screenLabel: screen.$1);
  }

  if (hasVacancy) {
    int? beds;
    if (hasTriple) beds = 3;
    if (beds == null && hasSharing) beds = readNumber(words.where((w) => int.tryParse(w) != null || _numberWords.containsKey(w)).toList());
    return VoiceCommand(action: VoiceAction.vacancyQuery, sharing: beds ?? (hasTriple ? 3 : null));
  }
  if (hasRent) {
    return VoiceCommand(action: VoiceAction.rentPayment, customerText: name, amountPaise: amount, day: day);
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
    return VoiceCommand(action: VoiceAction.advance, customerText: name, amountPaise: amount, day: day);
  }
  if (hasPending || (hasQuestion && name != null)) {
    return VoiceCommand(action: VoiceAction.pendingQuery, customerText: name);
  }
  if (hasHarvest) {
    return VoiceCommand(action: VoiceAction.harvestQuery, day: day);
  }
  return const VoiceCommand(action: VoiceAction.unknown);
}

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
    if (int.tryParse(w) != null || _numberWords.containsKey(w)) {
      final run = <String>[];
      var j = i;
      while (j < words.length && (int.tryParse(words[j]) != null || _numberWords.containsKey(words[j]))) {
        run.add(words[j]);
        j++;
      }
      // A number directly before a bag word is a bag count, not money.
      final isBagCount = j < words.length && _bagWords.contains(words[j]);
      if (!isBagCount) {
        final value = readNumber(run);
        if (value != null) numbers.add(value);
      }
      i = j;
    } else {
      i++;
    }
  }
  if (numbers.isEmpty) return null;
  return numbers.last * 100;
}

String _titleCase(String w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1);
