import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'app_action_registry.dart';
import '../core/cloud.dart';
import '../core/voice/local_commands.dart';
import 'firebase_voice.dart';

/// Supported voice locales for speech recognition and TTS.
abstract class VoiceLocales {
  static const String telugu = 'te_IN';
  static const String hindi = 'hi_IN';
  static const String tamil = 'ta_IN';
  static const String englishIndia = 'en_IN';

  static const List<String> supported = [
    telugu,
    hindi,
    tamil,
    englishIndia,
    'bn_IN',
    'mr_IN',
    'kn_IN',
    'ml_IN',
    'gu_IN',
    'pa_IN',
    'or_IN',
    'ur_IN',
    'as_IN',
  ];
}

enum VoiceActionType { navigate, search, back, unknown }

class VoiceAction {
  const VoiceAction({
    required this.type,
    required this.rawText,
    this.route,
    this.query,
    this.confirmationMessage,
    this.toolName,
    this.toolArgs,
    this.executed = false,
  });

  final VoiceActionType type;
  final String rawText;
  final String? route;
  final String? query;
  final String? confirmationMessage;
  final String? toolName;
  final Map<String, dynamic>? toolArgs;
  final bool executed;

  /// Stable, non-sensitive command contract for testing and action dispatch.
  Map<String, dynamic> toJson() {
    if (toolName != null)
      return {'name': toolName, 'args': toolArgs ?? <String, dynamic>{}};
    return switch (type) {
      VoiceActionType.navigate => {
        'name': 'navigate_to_screen',
        'args': {'route': route},
      },
      VoiceActionType.search => {
        'name': 'search_app',
        'args': {'query': query, 'scope': 'all'},
      },
      VoiceActionType.back => {'name': 'go_back', 'args': <String, dynamic>{}},
      VoiceActionType.unknown => {'type': 'unknown'},
    };
  }

  @override
  String toString() => 'VoiceAction(type: $type, executed: $executed)';
}

/// Optional hook for resolving unrecognized transcripts via a cloud AI later.
typedef CloudIntentFallback = Future<VoiceAction?> Function(
  String transcript,
  String? localeId,
);

/// Multilingual voice-to-action service using `speech_to_text` and `flutter_tts`
/// with a fast 0ms offline local matcher and Gemini Function Calling fallback
/// powered by [AppActionRegistry].
class VoiceActionService {
  VoiceActionService({
    SpeechToText? speechToText,
    FlutterTts? flutterTts,
    Dio? dio,
    this.cloudFallback,
    String? apiKey,
    String? proxyUrl,
  }) : _proxyUrl =
           proxyUrl ?? const String.fromEnvironment('VOICE_ACTION_ENDPOINT'),
       _apiKey = kDebugMode ? (apiKey ?? _geminiApiKey) : '',
       _speechClient = speechToText,
       _ttsClient = flutterTts,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 12),
               receiveTimeout: const Duration(seconds: 20),
             ),
           );

  static const String _geminiApiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const String _geminiModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3.5-flash-lite',
  );
  static const String _geminiEndpoint =
      'https://generativelanguage.googleapis.com/v1beta/models/$_geminiModel:generateContent';

  final String _apiKey;
  final String _proxyUrl;
  bool get _localTestRelay {
    final uri = Uri.tryParse(_proxyUrl);
    return kDebugMode &&
        uri != null &&
        uri.scheme == 'http' &&
        uri.host == '127.0.0.1';
  }

  bool get _validProxy {
    final uri = Uri.tryParse(_proxyUrl);
    return uri != null &&
        uri.userInfo.isEmpty &&
        uri.host.isNotEmpty &&
        (uri.scheme == 'https' || _localTestRelay);
  }

  bool get _firebase => !_validProxy && _apiKey.isEmpty && CloudConfig.isSet;
  bool get cloudConfigured => _validProxy || _apiKey.isNotEmpty || _firebase;
  bool _disposed = false;
  int _session = 0;
  int _speechReply = 0;
  Timer? _endTimer;
  void Function(String)? _onError;
  void Function(String)? _onStatus;

  SpeechToText? _speechClient;
  FlutterTts? _ttsClient;
  SpeechToText get _speech => _speechClient ??= SpeechToText();
  FlutterTts get _tts => _ttsClient ??= FlutterTts();
  final Dio _dio;
  CancelToken? _request;
  final CloudIntentFallback? cloudFallback;

  bool _speechInitialized = false;
  bool _ttsInitialized = false;
  bool _isListening = false;
  String? _activeLocaleId;

  bool get isListening => _isListening;
  bool get isAvailable => _speechInitialized;

  /// Initializes speech recognition and TTS. Safe to call multiple times.
  Future<bool> initialize({
    void Function(String)? onError,
    void Function(String)? onStatus,
  }) async {
    _onError = onError;
    _onStatus = onStatus;
    if (_disposed) return false;
    if (!_speechInitialized) {
      try {
        _speechInitialized = await _speech.initialize(
          onError: (err) {
            if (_disposed) return;
            _session++;
            _isListening = false;
            _onError?.call(err.errorMsg);
          },
          onStatus: (status) {
            if (_disposed) return;
            _onStatus?.call(status);
            if (status == 'done' || status == 'notListening') {
              // Native platforms may deliver the final result after "done".
              final session = _session;
              _endTimer?.cancel();
              _endTimer = Timer(const Duration(seconds: 2), () {
                if (!_disposed && session == _session && _isListening) {
                  _isListening = false;
                  _session++;
                  _onError?.call('No speech heard. Please try again.');
                }
              });
            }
          },
        );
      } catch (e) {
        debugPrint('Speech initialization failed (${e.runtimeType}).');
        _onError?.call('Microphone unavailable. Check microphone permission.');
      }
    }

    return _speechInitialized;
  }

  /// Returns available device locales for speech recognition.
  Future<List<LocaleName>> getAvailableLocales() async {
    if (!_speechInitialized) {
      await initialize();
    }
    return _speech.locales();
  }

  /// Starts listening for voice input.
  /// Pass [localeId] such as `te_IN`, `hi_IN`, `ta_IN`, `en_IN`, or `null`
  /// for the system default locale.
  /// Returns a validated action to the widget; resolution never navigates or speaks.
  Future<void> startListening({
    String? localeId,
    BuildContext? context,
    void Function(String partialText)? onPartialResult,
    required void Function(VoiceAction action) onAction,
    void Function(String error)? onError,
  }) async {
    await stopListening();
    await stopSpeaking();
    final session = _session;
    final ready = await initialize(onError: onError);
    if (_disposed || session != _session) return;
    if (!ready) {
      onError?.call('Speech recognition is not available on this device.');
      return;
    }

    if (_isListening) {
      await stopListening();
    }

    _activeLocaleId = localeId;
    _isListening = true;

    var delivered = false;
    _endTimer?.cancel();
    _endTimer = Timer(const Duration(seconds: 45), () {
      if (!_disposed && session == _session && _isListening) {
        unawaited(stopListening());
        onError?.call('Listening timed out. Please try again.');
      }
    });
    try {
      await _speech.listen(
        listenOptions: SpeechListenOptions(
          localeId: localeId,
          listenMode: ListenMode.confirmation,
          partialResults: true,
          cancelOnError: true,
        ),
        onResult: (SpeechRecognitionResult result) async {
          if (_disposed || session != _session || delivered) return;
          final words = result.recognizedWords.trim();
          if (words.isEmpty) return;

          if (!result.finalResult) {
            onPartialResult?.call(words);
            return;
          }

          delivered = true;
          _endTimer?.cancel();
          _isListening = false;
          final action = await processTranscript(
            words,
            localeId: _activeLocaleId,
            context: context,
          );

          if (!_disposed && session == _session) onAction(action);
        },
      );
    } catch (e) {
      debugPrint('Speech listening failed (${e.runtimeType}).');
      if (!_disposed && session == _session) {
        _isListening = false;
        onError?.call('Unable to listen. Please try again.');
      }
    }
  }

  /// Stops active listening.
  Future<void> stopListening() async {
    _session++;
    _request?.cancel('Voice session stopped');
    _endTimer?.cancel();
    _isListening = false;
    try {
      if (_speechClient != null) await _speechClient!.cancel();
    } catch (e) {
      debugPrint('Speech cancellation failed (${e.runtimeType}).');
    }
  }

  /// TTS is optional: a missing voice must not block microphone/actions.
  Future<void> speak(String text, {String? localeId}) async {
    if (_disposed || text.trim().isEmpty) return;
    final reply = ++_speechReply;
    try {
      await _tts.stop();
      if (!_ttsInitialized) {
        await _tts.setSpeechRate(0.5);
        _ttsInitialized = true;
      }
      if (_disposed || reply != _speechReply) return;
      if (localeId != null && localeId.isNotEmpty) {
        await _tts.setLanguage(localeId.replaceAll('_', '-'));
      }
      if (!_disposed && reply == _speechReply) await _tts.speak(text);
    } catch (e) {
      debugPrint('Voice reply unavailable (${e.runtimeType}).');
    }
  }

  Future<void> stopSpeaking() async {
    _speechReply++;
    try {
      if (_ttsClient != null) await _ttsClient!.stop();
    } catch (e) {
      debugPrint('Voice reply stop failed (${e.runtimeType}).');
    }
  }

  /// Processes a voice or text transcript:
  /// 1. Simple, high-frequency commands match locally in 0ms offline.
  /// 2. Natural, complex, or multi-parameter requests in English, Telugu,
  ///    Hindi, Tamil, or mixed speech are sent to Gemini Function Calling
  ///    with [AppActionRegistry.geminiFunctionDeclarations].
  /// 3. The widget executes the validated action with its current mounted context,
  ///    then speaks the actual execution result.
  Future<VoiceAction> processTranscript(
    String transcript, {
    String? localeId,
    BuildContext? context,
  }) async {
    final raw = transcript.trim();
    if (raw.isEmpty) {
      return parseIntent(raw, localeId: localeId);
    }

    if (raw.length > 500)
      return const VoiceAction(
        type: VoiceActionType.unknown,
        rawText: '',
        confirmationMessage: 'Please use a shorter command.',
      );
    final localAction = parseIntent(raw, localeId: localeId);
    final isComplex =
        localAction.type != VoiceActionType.search && _isComplexRequest(raw);

    // Fast 0ms offline path for simple, unambiguous commands.
    if (!isComplex && localAction.type != VoiceActionType.unknown) {
      return localAction;
    }

    // Private credentials belong in the local editor, never in a model request.
    if (RegExp(
      r'password|passphrase|\bpin\b|\botp\b|\bcvv\b|పాస్‌వర్డ్|पासवर्ड',
      caseSensitive: false,
    ).hasMatch(raw)) {
      return VoiceAction(
        type: VoiceActionType.unknown,
        rawText: '',
        confirmationMessage:
            'Please enter private passwords and codes directly in the app.',
      );
    }
    // Complex / natural / multi-parameter path -> Gemini Function Calling.
    final geminiAction = await resolveWithGemini(
      raw,
      localeId: localeId,
      context: context,
    );
    if (geminiAction != null) {
      return geminiAction;
    }

    // Optional custom cloudFallback hook if provided.
    if (cloudFallback != null) {
      try {
        final fallbackAction = await cloudFallback!(raw, localeId);
        if (fallbackAction != null) {
          return fallbackAction;
        }
      } catch (e) {
        debugPrint('Voice fallback failed (${e.runtimeType}).');
      }
    }

    // Never discard requested amounts/dates and open a default calculator.
    if (isComplex) {
      return VoiceAction(
        type: VoiceActionType.unknown,
        rawText: raw,
        confirmationMessage: _localizedMessage(
          localeId,
          en: 'Online voice help is unavailable. Please enter these details manually.',
          te: 'ఆన్‌లైన్ వాయిస్ సహాయం అందుబాటులో లేదు. వివరాలను నమోదు చేయండి.',
          hi: 'ऑनलाइन वॉइस सहायता उपलब्ध नहीं है। कृपया विवरण भरें।',
          ta: 'ஆன்லைன் குரல் உதவி கிடைக்கவில்லை. விவரங்களை உள்ளிடவும்.',
        ),
      );
    }
    return localAction;
  }

  /// Heuristic to detect multi-parameter or natural-language requests that
  /// should be resolved by Gemini Function Calling rather than simple keyword
  /// navigation.
  bool _isComplexRequest(String raw) {
    final hasDigits = RegExp(r'\p{Nd}', unicode: true).hasMatch(raw);
    if (hasDigits) return true;
    final wordCount = raw
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
    return wordCount >= 5;
  }

  /// Sends [transcript] with [AppActionRegistry.geminiFunctionDeclarations] to
  /// Gemini `generateContent` (`GEMINI_API_KEY` from `--dart-define`).
  /// Function calls are validated here and dispatched once by the widget.
  Future<VoiceAction?> resolveWithGemini(
    String transcript, {
    String? localeId,
    BuildContext? context,
  }) async {
    if (_disposed || !cloudConfigured) {
      debugPrint('VoiceActionService: cloud voice is not configured.');
      return null;
    }

    try {
      if (_firebase) {
        if (!safeVoicePrompt(transcript))
          return const VoiceAction(
            type: VoiceActionType.unknown,
            rawText: '',
            confirmationMessage: 'I couldn’t match those words. Try “GST 18% on 1000” or “Open backup”. Personal details stay in the app.',
          );
        if (!cloudReady)
          return const VoiceAction(
            type: VoiceActionType.unknown,
            rawText: '',
            confirmationMessage: 'Firebase is starting. Try again in a moment.',
          );
        _request?.cancel('New voice command');
        final request = CancelToken();
        _request = request;
        final call = await firebaseCommand(
          transcript,
          _geminiModel,
        ).timeout(const Duration(seconds: 25));
        if (request.isCancelled || _disposed) return null;
        if (call == null)
          return const VoiceAction(
            type: VoiceActionType.unknown,
            rawText: '',
            confirmationMessage:
                'Please include the screen name or all calculation details.',
          );
        return _validatedCall(call, transcript, localeId);
      }
      String? idToken;
      if (_validProxy && !_localTestRelay) {
        idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
        if (idToken == null)
          return VoiceAction(
            type: VoiceActionType.unknown,
            rawText: transcript,
            confirmationMessage: 'Please sign in to use online voice help.',
          );
      }
      _request?.cancel('New voice command');
      final request = CancelToken();
      _request = request;
      final response = await _dio
          .post<Map<String, dynamic>>(
            _validProxy ? _proxyUrl : _geminiEndpoint,
            cancelToken: request,
            options: Options(
              headers: {
                'Content-Type': 'application/json',
                if (!_validProxy) 'x-goog-api-key': _apiKey,
                if (idToken != null) 'Authorization': 'Bearer $idToken',
              },
            ),
            data: {
              'systemInstruction': {
                'parts': [
                  {
                    'text':
                        'You are the voice command router for MONOVA, an Indian finance, calculators, local records and services app. '
                        'Understand English, Telugu, Hindi, Tamil, and mixed/transliterated speech (Tenglish, Hinglish, Tanglish). '
                        'Never invent missing financial amounts, rates, durations, people, dates, or units. Ask a clarification instead. For simple interest use compounding simple; for compound interest retain requested frequency. Convert Indian lakh/crore and native-script digits to numbers. '
                        'Always call the single best matching function from the provided tools and extract all numeric, date, and text parameters accurately. '
                        'Today is ${DateTime.now().toIso8601String().split('T').first}. '
                        'Active user locale: ${localeId ?? 'en_IN'}.',
                  },
                ],
              },
              'contents': [
                {
                  'role': 'user',
                  'parts': [
                    {'text': transcript},
                  ],
                },
              ],
              'tools': [
                {
                  'functionDeclarations':
                      AppActionRegistry.geminiFunctionDeclarations,
                },
              ],
              'toolConfig': {
                'functionCallingConfig': {'mode': 'AUTO'},
              },
            },
          )
          .timeout(
            const Duration(seconds: 20),
            onTimeout: () {
              request.cancel('Voice request timed out');
              throw TimeoutException('Voice request timed out');
            },
          );

      final data = response.data;
      if (data == null) return null;

      final candidates = data['candidates'] as List<dynamic>?;
      if (candidates == null || candidates.isEmpty) return null;

      final content = candidates.first['content'] as Map<String, dynamic>?;
      final parts = content?['parts'] as List<dynamic>?;
      if (parts == null || parts.isEmpty) return null;

      if (parts
              .where((part) => part is Map && part['functionCall'] is Map)
              .length !=
          1)
        return null;
      Map<String, dynamic>? functionCall;

      for (final part in parts) {
        if (part is Map<String, dynamic>) {
          if (part['functionCall'] is Map) {
            functionCall = Map<String, dynamic>.from(
              part['functionCall'] as Map,
            );
            break;
          }
        }
      }

      if (functionCall == null || _disposed) return null;

      return _validatedCall(functionCall, transcript, localeId);
    } catch (e) {
      debugPrint('Voice resolution failed (${e.runtimeType}).');
      if (_firebase)
        return const VoiceAction(
          type: VoiceActionType.unknown,
          rawText: '',
          confirmationMessage: 'Online help couldn’t connect. Try again later or use a local command.',
        );
      return null;
    }
  }

  VoiceAction? _validatedCall(
    Map<String, dynamic> functionCall,
    String transcript,
    String? localeId,
  ) {
    final toolName = '${functionCall['name'] ?? ''}'.trim();
    if (toolName.isEmpty) return null;

    final rawArgs = functionCall['args'];
    if (rawArgs != null && rawArgs is! Map) return null;
    final toolArgs = rawArgs is Map
        ? Map<String, dynamic>.from(rawArgs)
        : <String, dynamic>{};

    final validation = AppActionRegistry.validateAction(toolName, toolArgs);
    if (validation != null) {
      return VoiceAction(
        type: VoiceActionType.unknown,
        rawText: transcript,
        confirmationMessage: validation,
      );
    }
    // Resolution is side-effect free. The widget dispatches exactly once.
    // No BuildContext is retained across this network request.
    final confirmation = _localizedToolConfirmation(
      localeId,
      toolName: toolName,
      args: toolArgs,
    );

    final actionType = switch (toolName) {
      'go_back' => VoiceActionType.back,
      'search_app' => VoiceActionType.search,
      _ => VoiceActionType.navigate,
    };

    return VoiceAction(
      type: actionType,
      rawText: transcript,
      route: toolArgs['route'] as String?,
      query: toolArgs['query'] as String?,
      confirmationMessage: confirmation,
      toolName: toolName,
      toolArgs: toolArgs,
      executed: false,
    );
  }

  String _localizedToolConfirmation(
    String? localeId, {
    required String toolName,
    required Map<String, dynamic> args,
    String? fallbackMessage,
  }) {
    switch (toolName) {
      case 'go_back':
        return _localizedMessage(
          localeId,
          en: 'Going back',
          te: 'వెనక్కి వెళ్తున్నాను',
          hi: 'वापस जा रहे हैं',
          ta: 'பின்னால் செல்கிறேன்',
        );
      case 'search_app':
        final q = '${args['query'] ?? ''}'.trim();
        return _localizedMessage(
          localeId,
          en: 'Searching for $q',
          te: '$q కోసం వెతుకుతున్నాను',
          hi: '$q खोज रहे हैं',
          ta: '$q தேடுகிறேன்',
        );
      case 'calculate_emi':
        return _localizedMessage(
          localeId,
          en: 'Calculating EMI',
          te: 'ఈఎంఐ లెక్కిస్తున్నాను',
          hi: 'ईएमआई की गणना कर रहे हैं',
          ta: 'இஎம்ஐ கணக்கிடுகிறேன்',
        );
      case 'calculate_interest':
        return _localizedMessage(
          localeId,
          en: 'Calculating interest',
          te: 'వడ్డీ లెక్కిస్తున్నాను',
          hi: 'ब्याज की गणना कर रहे हैं',
          ta: 'வட்டி கணக்கிடுகிறேன்',
        );
      case 'calculate_gst':
        return _localizedMessage(
          localeId,
          en: 'Calculating GST',
          te: 'జీఎస్టీ లెక్కిస్తున్నాను',
          hi: 'जीएसटी की गणना कर रहे हैं',
          ta: 'ஜிஎஸ்டி கணக்கிடுகிறேன்',
        );
      case 'split_bill':
        return _localizedMessage(
          localeId,
          en: 'Splitting the bill',
          te: 'బిల్లును విభజిస్తున్నాను',
          hi: 'बिल विभाजित कर रहे हैं',
          ta: 'பில்லைப் பிரிக்கிறேன்',
        );
      case 'calculate_age':
        return _localizedMessage(
          localeId,
          en: 'Calculating age',
          te: 'వయసు లెక్కిస్తున్నాను',
          hi: 'उम्र की गणना कर रहे हैं',
          ta: 'வயதைக் கணக்கிடுகிறேன்',
        );
      case 'calculate_rent':
        return _localizedMessage(
          localeId,
          en: 'Calculating rent',
          te: 'అద్దె లెక్కిస్తున్నాను',
          hi: 'किराए की गणना कर रहे हैं',
          ta: 'வாடகை கணக்கிடுகிறேன்',
        );
      case 'add_vault_entry':
        return _localizedMessage(
          localeId,
          en: 'Saved to Vault',
          te: 'వాల్ట్‌లో సేవ్ చేశాను',
          hi: 'वॉल्ट में सेव कर दिया है',
          ta: 'வால்ட்டில் சேமிக்கப்பட்டது',
        );
      case 'change_language':
        return _localizedMessage(
          localeId,
          en: 'Language updated',
          te: 'భాష మార్చబడింది',
          hi: 'भाषा बदल दी गई है',
          ta: 'மொழி மாற்றப்பட்டது',
        );
      case 'change_theme':
        return _localizedMessage(
          localeId,
          en: 'Theme updated',
          te: 'థీమ్ మార్చబడింది',
          hi: 'थीम बदल दी गई है',
          ta: 'தீம் மாற்றப்பட்டது',
        );
      default:
        return fallbackMessage ??
            _localizedMessage(
              localeId,
              en: 'Done',
              te: 'పూర్తయింది',
              hi: 'हो गया',
              ta: 'முடிந்தது',
            );
    }
  }

  /// Fast local intent matcher supporting English, Telugu, Hindi, Tamil,
  /// and mixed-language speech.
  VoiceAction parseIntent(String transcript, {String? localeId}) {
    final raw = transcript.trim();
    final lower = raw.toLowerCase();

    // 1. Back / navigation return
    if (_matchesAny(lower, const [
      'go back',
      'back',
      'previous',
      'వెనక్కి',
      'వెనకకు',
      'venakki',
      'वापस',
      'पीछे',
      'wapas',
      'பின்னால்',
      'திரும்பு',
    ])) {
      return VoiceAction(
        type: VoiceActionType.back,
        rawText: raw,
        confirmationMessage: _localizedMessage(
          localeId,
          en: 'Going back',
          te: 'వెనక్కి వెళ్తున్నాను',
          hi: 'वापस जा रहे हैं',
          ta: 'பின்னால் செல்கிறேன்',
        ),
      );
    }

    // 2. Search intent
    final searchQuery = _extractSearchQuery(raw, lower);
    if (searchQuery != null) {
      return VoiceAction(
        type: VoiceActionType.search,
        rawText: raw,
        query: searchQuery,
        confirmationMessage: _localizedMessage(
          localeId,
          en: 'Searching for $searchQuery',
          te: '$searchQuery కోసం వెతుకుతున్నాను',
          hi: '$searchQuery खोज रहे हैं',
          ta: '$searchQuery தேடுகிறேன்',
        ),
      );
    }

    // 3. Route navigation
    for (final entry in _routeKeywords.entries) {
      if (AppActionRegistry.allRoutes.contains(entry.key) &&
          _matchesAny(lower, entry.value)) {
        final label = _routeLabels[entry.key] ?? entry.key;
        return VoiceAction(
          type: VoiceActionType.navigate,
          rawText: raw,
          route: entry.key,
          confirmationMessage: _localizedMessage(
            localeId,
            en: 'Opening $label',
            te: '$label తెరుస్తున్నాను',
            hi: '$label खोल रहे हैं',
            ta: '$label திறக்கிறேன்',
          ),
        );
      }
    }

    return VoiceAction(
      type: VoiceActionType.unknown,
      rawText: raw,
      confirmationMessage: _localizedMessage(
        localeId,
        en: 'Sorry, I did not understand that.',
        te: 'క్షమించండి, నాకు అర్థం కాలేదు.',
        hi: 'माफ़ कीजिए, मैं समझ नहीं पाया।',
        ta: 'மன்னிக்கவும், எனக்குப் புரியவில்லை.',
      ),
    );
  }

  String? _extractSearchQuery(String raw, String lower) {
    const prefixes = [
      'search for ',
      'search ',
      'find ',
      'look up ',
      'వెతుకు ',
      'खोजो ',
      'ढूंढो ',
      'தேடு ',
    ];
    for (final prefix in prefixes) {
      if (lower.startsWith(prefix)) {
        final query = raw.substring(prefix.length).trim();
        if (query.isNotEmpty) return query;
      }
    }
    return null;
  }

  bool _matchesAny(String text, List<String> keywords) {
    for (final keyword in keywords) {
      final pattern = RegExp(
        r'(^|[\s,.;:!?])' + RegExp.escape(keyword) + r'(?=$|[\s,.;:!?])',
      );
      if (pattern.hasMatch(text)) return true;
    }
    return false;
  }

  String _localizedMessage(
    String? localeId, {
    required String en,
    required String te,
    required String hi,
    required String ta,
  }) {
    final code = (localeId ?? '').toLowerCase();
    if (code.startsWith('te')) return te;
    if (code.startsWith('hi')) return hi;
    if (code.startsWith('ta')) return ta;
    return en;
  }

  Future<void> dispose() async {
    _disposed = true;
    await stopListening();
    await stopSpeaking();
  }
}

const Map<String, String> _routeLabels = {
  '/home': 'Home',
  '/activity': 'Activity',
  '/groups': 'Groups',
  '/insights': 'Insights',
  '/accounts': 'Accounts',
  '/cards': 'Cards',
  '/lending': 'Lending',
  '/loans': 'Loans',
  '/planning': 'Planning',
  '/recurring': 'Recurring',
  '/ledger': 'Ledger',
  '/entries': 'Entries',
  '/purchases': 'Purchases',
  '/saved-cards': 'Saved Cards',
  '/backup': 'Backup',
  '/vault': 'Vault',
  '/services': 'Services',
  '/security': 'Security',
  '/tools': 'Tools',
  '/tools/emi': 'EMI Calculator',
  '/tools/interest': 'Interest Calculator',
  '/tools/gst': 'GST Calculator',
  '/tools/calculator': 'Calculator',
  '/tools/split': 'Split Calculator',
  '/tools/age': 'Age Calculator',
  '/tools/rent': 'Rent Calculator',
  '/settings': 'Settings',
  '/profile': 'Profile',
};

const Map<String, List<String>> _routeKeywords = {
  '/tools/emi': ['emi', 'loan calculator', 'ఈఎంఐ', 'ईएमआई', 'இஎம்ஐ'],
  '/tools/interest': ['interest', 'vaddi', 'byaj', 'వడ్డీ', 'ब्याज', 'வட்டி'],
  '/tools/gst': ['gst', 'tax calculator', 'జీఎస్టీ', 'जीएसटी', 'ஜிஎஸ்டி'],
  '/tools/split': [
    'bill split',
    'split bill',
    'split',
    'బిల్ స్ప్లిట్',
    'స్ప్లిట్',
    'बिल स्प्लिट',
  ],
  '/tools/age': [
    'age calculator',
    'my age',
    'check age',
    'vayasu',
    'వయసు',
    'వయస్సు',
    'उम्र',
    'வயது',
  ],
  '/tools/rent': ['rent', 'adde', 'kiraya', 'అద్దె', 'किराया', 'வாடகை'],
  '/tools/calculator': [
    'normal calculator',
    'calculator',
    'calc',
    'క్యాలిక్యులేటర్',
    'కాలిక్యులేటర్',
    'कैलकुलेटर',
    'கால்குலேட்டர்',
  ],
  '/tools': ['all tools', 'tools', 'టూల్స్', 'टूल्स', 'கருவிகள்'],
  '/home': ['home', 'dashboard', 'హోమ్', 'होम', 'முகப்பு'],
  '/activity': ['activity', 'యాక్టివిటీ', 'गतिविधि', 'செயல்பாடு'],
  '/groups': ['groups', 'group', 'గ్రూప్స్', 'समूह', 'குழுக்கள்'],
  '/insights': ['insights', 'analytics', 'ఇన్సైట్స్', 'इनसाइट्स'],
  '/accounts': ['accounts', 'account', 'అకౌంట్స్', 'खाते', 'கணக்குகள்'],
  '/saved-cards': ['saved cards', 'సేవ్డ్ కార్డ్స్'],
  '/cards': ['cards', 'credit card', 'కార్డ్స్', 'कार्ड', 'அட்டைகள்'],
  '/lending': ['lending', 'borrowing', 'అప్పు', 'उधार', 'கடன்'],
  '/loans': ['loans', 'loan', 'లోన్స్', 'लोन'],
  '/planning': ['planning', 'budget', 'savings', 'బడ్జెట్', 'बजट', 'பட்ஜெட்'],
  '/recurring': ['recurring', 'subscriptions'],
  '/ledger': ['ledger', 'khata', 'ఖాతా', 'खाता', 'பேரேடு'],
  '/entries': ['entries', 'transactions', 'ఎంట్రీస్', 'लेनदेन'],
  '/purchases': ['purchases', 'expenses', 'ఖర్చులు', 'खर्च', 'செலவுகள்'],
  '/backup': ['backup', 'బ్యాకప్', 'बैकअप'],
  '/vault': [
    'vault',
    'passwords',
    'password',
    'notes',
    'వాల్ట్',
    'పాస్‌వర్డ్',
    'वॉल्ट',
    'पासवर्ड',
  ],
  '/services': ['services', 'సర్వీసెస్', 'सेवाएं'],
  '/security': ['security', 'suraksha', 'సెక్యూరిటీ', 'सुरक्षा', 'பாதுகாப்பு'],
  '/settings': [
    'settings',
    'setting',
    'సెట్టింగ్స్',
    'సెట్టింగ్‌లు',
    'सेटिंग्स',
    'அமைப்புகள்',
  ],
  '/profile': ['profile', 'ప్రొఫైల్', 'प्रोफ़ाइल', 'சுயவிவரம்'],
};
