import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Speech to text, behind an interface so another recogniser (offline or cloud) can replace it later.
abstract class VoiceInput {
  /// Whether this build can listen at all. True on Android, iOS and web (the browser's speech API).
  bool get supported;

  /// Prepares the recogniser. Returns false when the microphone or recogniser is not available.
  Future<bool> init();

  /// Starts listening in [localeId] (for example te-IN, hi-IN or en-IN). [onText] gets partial and final text.
  /// [onError] gets a message the user can read, for example when the microphone permission is refused.
  Future<void> listen({
    required String localeId,
    required void Function(String text, bool finalResult) onText,
    required void Function(String message) onError,
  });

  Future<void> stop();

  /// The locales this device can recognise, as ids such as te-IN.
  Future<List<String>> locales();
}

/// The recognition locale for an app language code (see AppLang in i18n.dart). Indian English is the fallback.
String speechLocaleFor(String appLangCode) {
  switch (appLangCode) {
    case 'hi':
      return 'hi-IN';
    case 'te':
      return 'te-IN';
    default:
      return 'en-IN';
  }
}

/// Picks the locale to use from the device's list: [preferred] when the device has it, otherwise en-IN,
/// otherwise the first locale. Returns null when the list is empty.
String? pickSpeechLocale(List<String> available, String preferred) {
  if (available.isEmpty) return null;
  String norm(String id) => id.replaceAll('_', '-').toLowerCase();
  for (final id in available) {
    if (norm(id) == norm(preferred)) return id;
  }
  for (final id in available) {
    if (norm(id) == 'en-in') return id;
  }
  return available.first;
}

/// Uses the device's own recogniser: Google speech services on Android, Siri on iOS, and the browser's
/// Web Speech API on web (Chrome and Edge; needs the microphone permission and an https or localhost page).
class DeviceVoiceInput implements VoiceInput {
  DeviceVoiceInput() : _speech = SpeechToText();

  final SpeechToText _speech;
  bool _ready = false;

  // Callbacks of the listen session in progress. The recogniser reports errors and the end of a session
  // through the callbacks given to initialize, so they are forwarded here.
  void Function(String message)? _onError;
  void Function()? _onSessionEnd;
  String _lastWords = '';

  @override
  bool get supported {
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  Future<bool> init() async {
    if (!supported) return false;
    if (_ready) return true;
    try {
      _ready = await _speech.initialize(
        onError: (error) {
          _onError?.call(_describeError(error.errorMsg));
          _onSessionEnd?.call();
        },
        onStatus: (status) {
          if (status == 'notListening' || status == 'done') _onSessionEnd?.call();
        },
      );
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  String _describeError(String code) {
    if (code.contains('permission') || code.contains('not-allowed') || code.contains('not_allowed')) {
      return kIsWeb
          ? 'The microphone is blocked for this site. Click the lock icon in the address bar, set Microphone to Allow, then reload the page. Or type the entry instead.'
          : 'Microphone permission was refused. Allow it in settings, or type the entry instead.';
    }
    if (code.contains('no_speech') || code.contains('no-speech')) {
      return 'I did not hear anything. Tap the mic and try again, or type the entry.';
    }
    if (code.contains('network')) {
      return 'Speech needs an internet connection for this language. Check the connection, or type the entry.';
    }
    return 'Speech stopped ($code). You can type the entry instead.';
  }

  @override
  Future<void> listen({
    required String localeId,
    required void Function(String text, bool finalResult) onText,
    required void Function(String message) onError,
  }) async {
    if (!await init()) {
      onError(kIsWeb
          ? 'Voice input needs Chrome or Edge on this page. Type your entry instead.'
          : 'Speech is not available on this phone. You can type the entry instead.');
      return;
    }
    _lastWords = '';
    _onError = onError;
    _onSessionEnd = () {
      // The session ended without a final result (silence, or the browser stopped it): close it with the last words.
      onText(_lastWords, true);
    };
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: localeId,
        partialResults: true,
        listenMode: ListenMode.dictation,
      ),
      onResult: (r) {
        _lastWords = r.recognizedWords;
        onText(r.recognizedWords, r.finalResult);
      },
    );
  }

  @override
  Future<void> stop() => _speech.stop();

  @override
  Future<List<String>> locales() async {
    if (!await init()) return const [];
    return [for (final l in await _speech.locales()) l.localeId];
  }
}
