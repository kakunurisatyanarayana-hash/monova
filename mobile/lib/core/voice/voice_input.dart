import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Speech to text, behind an interface so another recogniser (offline or cloud) can replace it later.
abstract class VoiceInput {
  /// Whether this device can listen at all (false on web and desktop builds).
  bool get supported;

  /// Prepares the recogniser. Returns false when the microphone or recogniser is not available.
  Future<bool> init();

  /// Starts listening in [localeId] (for example te-IN, hi-IN or en-IN). [onText] gets partial and final text.
  Future<void> listen({
    required String localeId,
    required void Function(String text, bool finalResult) onText,
    required void Function(String message) onError,
  });

  Future<void> stop();

  /// The locales this device can recognise, as ids such as te-IN.
  Future<List<String>> locales();
}

/// Uses the phone's own recogniser (Google speech services on Android). Free; online unless the language pack is installed.
class DeviceVoiceInput implements VoiceInput {
  DeviceVoiceInput() : _speech = SpeechToText();

  final SpeechToText _speech;
  bool _ready = false;

  @override
  bool get supported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  Future<bool> init() async {
    if (!supported) return false;
    if (_ready) return true;
    try {
      _ready = await _speech.initialize();
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  @override
  Future<void> listen({
    required String localeId,
    required void Function(String text, bool finalResult) onText,
    required void Function(String message) onError,
  }) async {
    if (!await init()) {
      onError('Speech is not available on this phone. You can type the entry instead.');
      return;
    }
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: localeId,
        partialResults: true,
        listenMode: ListenMode.dictation,
      ),
      onResult: (r) => onText(r.recognizedWords, r.finalResult),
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
