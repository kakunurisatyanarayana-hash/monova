import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:monova_app/services/app_action_registry.dart';
import 'package:monova_app/services/voice_action_service.dart';
import 'package:monova_app/features/tools/tools_screens.dart';
import 'package:monova_app/core/format.dart';
import 'package:monova_app/core/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'duplicate final and late cancelled speech cannot navigate twice',
    (tester) async {
      final speech = FakeSpeech();
      final service = VoiceActionService(
        speechToText: speech,
        flutterTts: SilentTts(),
        apiKey: '',
      );
      var delivered = 0;
      await service.startListening(onAction: (_) => delivered++);
      final callback = speech.result!;
      final result = SpeechRecognitionResult.init([
        const SpeechRecognitionWords('open backup', null, 1),
      ], ResultType.finalResult);
      callback(result);
      callback(result);
      await tester.pump();
      expect(delivered, 1);
      await service.startListening(onAction: (_) => delivered++);
      final cancelled = speech.result!;
      await service.stopListening();
      cancelled(result);
      await tester.pump();
      expect(delivered, 1);
      await service.dispose();
    },
  );

  testWidgets('silence ends listening and reports an actionable error', (
    tester,
  ) async {
    final speech = FakeSpeech();
    final service = VoiceActionService(
      speechToText: speech,
      flutterTts: SilentTts(),
      apiKey: '',
    );
    String? error;
    await service.startListening(
      onAction: (_) => fail('No speech'),
      onError: (e) => error = e,
    );
    speech.status!('done');
    await tester.pump(const Duration(seconds: 3));
    expect(service.isListening, false);
    expect(error, contains('No speech'));
    await service.dispose();
  });

  testWidgets(
    'yearly compounding and zero interest reach the actual calculator',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: const InterestCalculatorScreen(
            initialParams: {
              'principal': 10000,
              'rate': 10,
              'tenure': 2,
              'termUnit': 'years',
              'compounding': 'yearly',
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(money(12100)), findsOneWidget);
      expect(find.text('Yearly'), findsOneWidget);
      await tester.pumpWidget(
        MaterialApp(
          theme: MonovaTheme.build(Brightness.light),
          home: const InterestCalculatorScreen(
            initialParams: {
              'principal': 5000,
              'rate': 0,
              'tenure': 1,
              'termUnit': 'months',
              'compounding': 'simple',
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(money(5000)), findsNWidgets(2));
      expect(find.text(money(0)), findsWidgets);
      final fields = tester.widgetList<TextField>(find.byType(TextField));
      expect(fields.any((field) => field.controller?.text == '1'), true);
    },
  );

  VoiceActionService fixture(
    String name,
    Map<String, dynamic> args, {
    void Function(RequestOptions)? inspect,
  }) {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          inspect?.call(request);
          handler.resolve(
            Response(
              requestOptions: request,
              data: {
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {
                          'functionCall': {'name': name, 'args': args},
                        },
                      ],
                    },
                  },
                ],
              },
            ),
          );
        },
      ),
    );
    return VoiceActionService(dio: dio, apiKey: 'unit-test-not-a-real-key');
  }

  for (final item in <(String, String, String)>[
    ('open backup', 'en_IN', '/backup'),
    ('సెట్టింగ్స్ తెరువు', 'te_IN', '/settings'),
    ('बैकअप खोलो', 'hi_IN', '/backup'),
    ('backup తెరువు', 'te_IN', '/backup'),
  ]) {
    test('offline local: ${item.$1}', () async {
      final service = VoiceActionService(apiKey: '');
      final action = await service.processTranscript(
        item.$1,
        localeId: item.$2,
      );
      expect(action.type, VoiceActionType.navigate);
      expect(action.route, item.$3);
      expect(action.executed, false);
    });
  }

  test('substring cashback must not go back', () {
    expect(
      VoiceActionService(apiKey: '').parseIntent('cashback').type,
      VoiceActionType.unknown,
    );
  });

  test('search with digits stays local and preserves query', () async {
    final action = await VoiceActionService(apiKey: '')
        .processTranscript('search invoice 123');
    expect(action.type, VoiceActionType.search);
    expect(action.query, 'invoice 123');
  });

  test('empty and offline complex input cannot execute defaults', () async {
    final service = VoiceActionService(apiKey: '');
    expect((await service.processTranscript('')).type, VoiceActionType.unknown);
    final result = await service.processTranscript(
      'EMI 500000 at 10 for 24 months',
    );
    expect(result.type, VoiceActionType.unknown);
    expect(result.confirmationMessage, contains('unavailable'));
    expect(result.executed, false);
  });

  for (final item in <(String, String, Map<String, dynamic>)>[
    (
      'EMI 500000 at 10 for 24 months',
      'calculate_emi',
      {'principal': 500000, 'rate': 10, 'tenure': 24, 'termUnit': 'months'},
    ),
    (
      '5000 మీద 0 వడ్డీ 2 సంవత్సరాలు',
      'calculate_interest',
      {
        'principal': 5000,
        'rate': 0,
        'tenure': 2,
        'termUnit': 'years',
        'compounding': 'simple',
      },
    ),
    (
      '1000 पर 18 प्रतिशत GST जोड़ो',
      'calculate_gst',
      {'amount': 1000, 'gstRate': 18, 'mode': 'exclusive'},
    ),
    (
      'dinner 1200 ni 4 people ki split cheyyi',
      'split_bill',
      {'amount': 1200, 'people': 4},
    ),
  ]) {
    test('Gemini fixture preserves all parameters: ${item.$2}', () async {
      final service = fixture(
        item.$2,
        item.$3,
        inspect: (request) {
          expect(request.headers['x-goog-api-key'], 'unit-test-not-a-real-key');
          expect(request.data['tools'][0]['functionDeclarations'], isNotEmpty);
        },
      );
      final action = await service.processTranscript(item.$1);
      expect(action.toolName, item.$2);
      expect(action.toolArgs, item.$3);
      expect(action.executed, false);
    });
  }

  for (final args in <Map<String, dynamic>>[
    {'route': '/not-a-route'},
    {'route': '/ledger', 'id': '../settings'},
    {'route': '/backup', 'unexpected': true},
  ]) {
    test('reject route injection: $args', () {
      expect(
        AppActionRegistry.validateAction('navigate_to_screen', args),
        isNotNull,
      );
    });
  }

  test('reject invalid numeric, date, enum and unsupported entry values', () {
    for (final amount in [-1, double.nan, double.infinity, '500', 0]) {
      expect(
        AppActionRegistry.validateAction('calculate_gst', {
          'amount': amount,
          'gstRate': 18,
          'mode': 'exclusive',
        }),
        isNotNull,
      );
    }
    expect(
      AppActionRegistry.validateAction('calculate_age', {
        'birthDate': '2026-02-31',
      }),
      isNotNull,
    );
    expect(
      AppActionRegistry.validateAction('calculate_age', {
        'birthDate': '2000-02-29',
        'birthTime': '25:00',
      }),
      isNotNull,
    );
    expect(
      AppActionRegistry.validateAction('change_theme', {'mode': 'purple'}),
      isNotNull,
    );
    expect(
      AppActionRegistry.validateAction('quick_add_entry', {
        'kind': 'transfer',
        'amount': 50,
      }),
      isNotNull,
    );
    expect(
      AppActionRegistry.validateAction('calculate_emi', {'principal': 500}),
      isNotNull,
    );
  });

  test('invalid Gemini tool is never executable', () async {
    final action = await fixture(
      'erase_all_data',
      {},
    ).processTranscript('erase all my data now please');
    expect(action.type, VoiceActionType.unknown);
    expect(action.toolName, isNull);
  });

  testWidgets('registry preserves calculator extra and search URL parameters', (
    tester,
  ) async {
    late BuildContext activeContext;
    Map<String, dynamic>? received;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) {
            activeContext = context;
            return const Scaffold();
          },
        ),
        GoRoute(
          path: '/tools/emi',
          builder: (context, state) {
            activeContext = context;
            received = Map<String, dynamic>.from(state.extra as Map);
            return const Scaffold(body: Text('EMI'));
          },
        ),
        GoRoute(
          path: '/voice-search',
          builder: (_, state) =>
              Scaffold(body: Text(state.uri.queryParameters['q'] ?? 'missing')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    final args = {
      'principal': 500000,
      'rate': 10,
      'tenure': 24,
      'termUnit': 'months',
    };
    final result = await AppActionRegistry.executeAction(
      activeContext,
      'calculate_emi',
      args,
    );
    await tester.pumpAndSettle();
    expect(result.success, true);
    expect(received, args);
    final searched = await AppActionRegistry.executeAction(
      activeContext,
      'search_app',
      {'query': 'Ravi & sons 123', 'scope': 'entries'},
    );
    await tester.pumpAndSettle();
    expect(searched.success, true);
    expect(find.text('Ravi & sons 123'), findsOneWidget);
  });
}

class SilentTts extends Fake implements FlutterTts {
  @override
  Future<dynamic> stop() async => 1;
}

class FakeSpeech extends Fake implements SpeechToText {
  SpeechResultListener? result;
  SpeechStatusListener? status;

  @override
  Future<bool> initialize({
    SpeechErrorListener? onError,
    SpeechStatusListener? onStatus,
    dynamic debugLogging = false,
    Duration finalTimeout = SpeechToText.defaultFinalTimeout,
    List<SpeechConfigOption>? options,
  }) async {
    status = onStatus;
    return true;
  }

  @override
  Future<dynamic> cancel() async {}

  @override
  Future<dynamic> listen({
    SpeechResultListener? onResult,
    Duration? listenFor,
    Duration? pauseFor,
    String? localeId,
    SpeechSoundLevelChange? onSoundLevelChange,
    dynamic cancelOnError = false,
    dynamic partialResults = true,
    dynamic onDevice = false,
    ListenMode listenMode = ListenMode.confirmation,
    dynamic sampleRate = 0,
    SpeechListenOptions? listenOptions,
  }) async {
    result = onResult;
  }
}
