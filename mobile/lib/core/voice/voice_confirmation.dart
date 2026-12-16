import '../i18n.dart';

/// What the user said when MONOVA asked "save this?" by voice.
enum VoiceAnswer { yes, no, unclear }

/// Words for yes and no in English, Hindi and Telugu (romanised and in script).
/// "No" is checked first, so "no, not yes" or "vaddu" is never read as a yes.
const _noWords = {
  'no', 'nope', 'nah', 'cancel', 'stop', 'dont', "don't", 'do not', 'not',
  'nahi', 'nahin', 'mat', 'vaddu', 'vadhu', 'leve', 'lev', 'kaadu', 'kadu', 'వద్దు', 'లేదు', 'కాదు', 'కాన్సిల్', 'रद्द',
  'नहीं', 'ना', 'मत', 'रुको',
};
const _yesWords = {
  'yes', 'yeah', 'yep', 'yup', 'ok', 'okay', 'confirm', 'save', 'correct', 'sure', 'do it', 'add it',
  'haan', 'han', 'ha', 'ji', 'theek', 'thik', 'sahi', 'avunu', 'avunandi', 'aunu', 'sare', 'saree', 'అవును', 'ఔను', 'సరే', 'ఓకే',
  'हाँ', 'हां', 'ठीक', 'जी', 'सही', 'ओके',
};

/// Reads a spoken answer. Words are compared whole, so "yes" inside a longer sentence still counts only
/// when it is the answer; sentences with both kinds of word are unclear.
VoiceAnswer parseVoiceAnswer(String said) {
  final text = said.toLowerCase().replaceAll(RegExp(r"[^\p{L}\p{M}\s']", unicode: true), ' ');
  final padded = ' ${text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).join(' ')} ';
  bool has(String phrase) => padded.contains(' $phrase ');
  final no = _noWords.any(has);
  final yes = _yesWords.any(has);
  if (no && yes) return VoiceAnswer.unclear;
  if (no) return VoiceAnswer.no;
  if (yes) return VoiceAnswer.yes;
  return VoiceAnswer.unclear;
}

/// The spoken question's ending: how to answer it. Spoken in the reply language, English if not translated.
String voiceYesNoPrompt(AppLang language) => switch (language) {
  AppLang.te => 'సేవ్ చేయడానికి అవును, రద్దు చేయడానికి వద్దు అని చెప్పండి.',
  AppLang.hi => 'सेव करने के लिए हाँ, रद्द करने के लिए नहीं कहें।',
  _ => 'Say yes to save, or no to cancel.',
};

/// Shown when the answer was not clear.
String voiceUnclearAnswer(AppLang language) => switch (language) {
  AppLang.te => 'అర్థం కాలేదు. అవును లేదా వద్దు అని చెప్పండి.',
  AppLang.hi => 'समझ नहीं आया। हाँ या नहीं कहें।',
  _ => "I didn't catch that. Say yes or no.",
};

/// Shown after the user says no.
String voiceCancelled(AppLang language) => switch (language) {
  AppLang.te => 'రద్దు చేశాను. ఏమీ సేవ్ కాలేదు.',
  AppLang.hi => 'रद्द कर दिया। कुछ सेव नहीं हुआ।',
  _ => 'Cancelled. Nothing was saved.',
};
