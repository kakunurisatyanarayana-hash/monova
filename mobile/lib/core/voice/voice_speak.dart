import 'package:flutter_tts/flutter_tts.dart';

import '../i18n.dart';
import 'voice_diagnostics.dart';
import 'name_sound.dart';
import '../local_store.dart';

/// Saved on/off choice for reading answers aloud. Default on.
const voiceReadAloudKey = 'monova.voice_read_aloud';

/// Resolve each turn independently. Never change the user's menu language.
AppLang voiceReplyLanguage(String words, String speechLocale) {
  final selected = AppLang.fromCode(
    speechLocale.toLowerCase().split(RegExp('[-_]')).first,
  );
  if (RegExp(r'[\u0C05-\u0C39\u0C58-\u0C61]').hasMatch(words)) {
    return AppLang.te;
  }
  if (selected == AppLang.en &&
      RegExp(
        r'\b(cheyyi|cheyi|cheyandi|cheyyandi|cheppu|cheppandi|pettandi|pettu|entha|entayindi|enthaindi|rupayalu|khatalo|kharchu|jodinchu)\b',
        caseSensitive: false,
      ).hasMatch(words)) {
    return AppLang.te;
  }
  return selected;
}

/// The text-to-speech locale for an app language. Every Indian language the app shows has its own -IN locale.
String ttsLocaleFor(AppLang lang) {
  switch (lang) {
    case AppLang.en:
      return 'en-IN';
    case AppLang.hi:
      return 'hi-IN';
    case AppLang.te:
      return 'te-IN';
    case AppLang.bn:
      return 'bn-IN';
    case AppLang.mr:
      return 'mr-IN';
    case AppLang.ta:
      return 'ta-IN';
    case AppLang.kn:
      return 'kn-IN';
    case AppLang.ml:
      return 'ml-IN';
    case AppLang.gu:
      return 'gu-IN';
    case AppLang.pa:
      return 'pa-IN';
    case AppLang.or:
      return 'or-IN';
    case AppLang.ur:
      return 'ur-IN';
    case AppLang.as:
      return 'as-IN';
  }
}

/// Reads answers aloud with the device's text-to-speech engine. Every call is guarded, so a missing
/// engine (or a platform without one) never breaks the voice sheet.
class VoiceSpeaker {
  VoiceSpeaker({FlutterTts? tts}) : _injected = tts;

  final FlutterTts? _injected;
  FlutterTts? _own;
  String? unavailableLocale;
  int _generation = 0;

  /// The in-memory copy of the saved preference. The sheet reads this; [loadPreference] and [setEnabled] keep it in step.
  static bool enabled = true;

  /// Reads the saved choice into [enabled]. Keeps the default (on) when nothing is saved or storage fails.
  static Future<void> loadPreference() async {
    try {
      enabled = (await LocalStore.open()).readFlag(voiceReadAloudKey) ?? true;
    } catch (error) {
      voiceFailure('read speech preference', error);
      enabled = true;
    }
  }

  /// Saves the choice on this phone and updates [enabled].
  static Future<void> setEnabled(bool on) async {
    enabled = on;
    try {
      await (await LocalStore.open()).writeFlag(voiceReadAloudKey, on);
    } catch (error) {
      voiceFailure('save speech preference', error);
      // The choice still applies for this session.
    }
  }

  FlutterTts get _tts => _injected ?? (_own ??= FlutterTts());

  /// Speaks [text] in the language of [langCode] (an AppLang code such as 'hi'). Cuts off any speech already running.
  Future<void> speak(String text, {String langCode = 'en'}) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    final generation = ++_generation;
    try {
      await _tts.stop();
      if (generation != _generation) return;
      final locale = ttsLocaleFor(AppLang.fromCode(langCode));
      unavailableLocale = null;
      final available = await _tts.isLanguageAvailable(locale);
      if (generation != _generation) return;
      if (available == false || available == 0 || available == '0') {
        unavailableLocale = locale;
        return;
      }
      // FlutterTts shares an engine across sheets. Select the requested voice
      // for each turn instead of relying on a previous sheet's locale.
      final result = await _tts.setLanguage(locale);
      if (generation != _generation) return;
      if (result == false || result == 0 || result == '0') {
        unavailableLocale = locale;
        return;
      }
      if (generation != _generation) return;
      await _tts.speak(locale == 'te-IN' ? teluguSpeechText(clean) : clean);
    } catch (error) {
      if (generation == _generation) {
        unavailableLocale = ttsLocaleFor(AppLang.fromCode(langCode));
      }
      voiceFailure('text to speech', error);
      // No text-to-speech engine, or the engine refused the text. The answer is still on screen.
    }
  }

  Future<void> stop() async {
    _generation++;
    try {
      await _tts.stop();
    } catch (error) {
      voiceFailure('text to speech stop', error);
    }
  }
}
