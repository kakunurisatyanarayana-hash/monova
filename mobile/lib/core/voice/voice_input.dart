import '../i18n.dart';
import 'dart:async';

import 'voice_session.dart';
import 'voice_diagnostics.dart';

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
String speechLocaleFor(String appLangCode) =>
    AppLang.values.any((lang) => lang.code == appLangCode)
        ? '$appLangCode-IN'
        : 'en-IN';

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

String speechRetryMessage(String localeId) {
  final code = localeId.toLowerCase().split(RegExp('[-_]')).first;
  final language = AppLang.values.firstWhere(
    (lang) => lang.code == code, orElse: () => currentLang,
  );
  return translatedLabel('voice_retry_speech', language);
}

/// Uses the device's own recogniser: Google speech services on Android, Siri on iOS, and the browser's
/// Web Speech API on web (Chrome and Edge; needs the microphone permission and an https or localhost page).
class DeviceVoiceInput implements VoiceInput {
  DeviceVoiceInput() : _speech = SpeechToText();

  final SpeechToText _speech;
  bool _ready = false;
  String? _initProblem;
  String _localeId = speechLocaleFor(currentLang.code);

  // Callbacks of the listen session in progress. The recogniser reports errors and the end of a session
  // through the callbacks given to initialize, so they are forwarded here.
  VoiceTranscriptSession? _session;
  Timer? _finishTimer;

  @override
  bool get supported {
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  Future<bool> init() async {
    if (!supported) return false;
    if (_ready) return true;
    _initProblem = null;
    try {
      _ready = await _speech.initialize(
        onError: (error) {
          _finishTimer?.cancel();
          _initProblem = _describeError(error.errorMsg);
          _session?.fail(_initProblem!);
        },
        onStatus: (status) {
          if ((status == 'notListening' || status == 'done') &&
              !_speech.isListening) {
            // Native engines may send their final words after notListening.
            final session = _session;
            _finishTimer?.cancel();
            if (session != null) {
              _finishTimer = Timer(const Duration(seconds: 2), session.finish);
            }
          }
        },
      );
    } catch (error) {
      voiceFailure('speech initialization', error);
      _ready = false;
    }
    return _ready;
  }

  String _describeError(String code) {
    if (code.contains('permission') ||
        code.contains('not-allowed') ||
        code.contains('not_allowed')) {
      return kIsWeb
          ? 'The microphone is blocked for this site. Click the lock icon in the address bar, set Microphone to Allow, then reload the page. Or type the entry instead.'
          : 'Microphone permission was refused. Allow it in settings, or type the entry instead.';
    }
    if (code.contains('network')) {
      return 'Speech needs an internet connection for this language. Check the connection, or type the entry.';
    }
    return speechRetryMessage(_localeId);
  }

  @override
  Future<void> listen({
    required String localeId,
    required void Function(String text, bool finalResult) onText,
    required void Function(String message) onError,
  }) async {
    _localeId = localeId;
    if (!await init()) {
      onError(
        _initProblem ??
            (kIsWeb
                ? 'Voice input needs Chrome or Edge on this page. Type your entry instead.'
                : 'Speech is not available on this phone. You can type the entry instead.'),
      );
      return;
    }
    await stop();
    final session = VoiceTranscriptSession(onText: onText, onError: onError);
    _session = session;
    try {
      await _speech.listen(
        listenOptions: SpeechListenOptions(
          localeId: localeId,
          partialResults: true,
          // A pauseFor timeout also runs before the first transcript. Slow
          // recognizers can still be decoding a sentence at that point.
          listenMode: ListenMode.dictation,
          listenFor: const Duration(seconds: 30),
        ),
        onResult: (r) {
          if (!identical(session, _session)) return;
          if (r.finalResult) {
            _finishTimer?.cancel();
          } else if (kIsWeb && r.recognizedWords.trim().isNotEmpty) {
            // Chrome streams partial transcripts in continuous mode. Count
            // silence only after words arrive, never during mic startup.
            _finishTimer?.cancel();
            _finishTimer = Timer(const Duration(milliseconds: 1800), session.finish);
          }
          session.result(r.recognizedWords, r.finalResult);
        },
      );
    } catch (error) {
      voiceFailure('speech start', error);
      session.fail(
        'The microphone could not start. Try again, or type the entry.',
      );
    }
  }

  @override
  Future<void> stop() async {
    _finishTimer?.cancel();
    _session?.cancel();
    _session = null;
    if (!_ready) return;
    try {
      await _speech.stop();
    } catch (error) {
      voiceFailure('speech stop', error);
    }
  }

  @override
  Future<List<String>> locales() async {
    if (!await init()) return const [];
    return [for (final l in await _speech.locales()) l.localeId];
  }
}
