import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:monova_app/core/cloud.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/voice/voice_input.dart';
import 'package:monova_app/core/voice/voice_speak.dart';
import 'package:monova_app/features/tools/gst_calculator_screen.dart';
import 'package:monova_app/features/voice/voice_sheet.dart';
import 'package:monova_app/services/voice_action_service.dart';

class TestVoiceInput implements VoiceInput {
  void Function(String, bool)? emit;
  @override
  bool get supported => true;
  @override
  Future<bool> init() async => true;
  @override
  Future<List<String>> locales() async => ['en-IN', 'hi-IN', 'te-IN'];
  @override
  Future<void> stop() async {}
  @override
  Future<void> listen({
    required String localeId,
    required void Function(String, bool) onText,
    required void Function(String) onError,
  }) async {
    emit = onText;
  }
}

class TestVoiceSpeaker extends VoiceSpeaker {
  final replies = <String>[];
  @override
  Future<void> stop() async {}
  @override
  Future<void> speak(String text, {String langCode = 'en'}) async {
    replies.add(text);
  }
}

/// Reused by the Android instrumentation test. Real speech input is checked separately.
void geminiVoiceIntegrationTests() {
  setUp(() {
    kOnlineVoiceEnabled = true;
    SharedPreferences.setMockInitialValues({'monova.mic_explained': true,
      'monova.voice.cloudConsent': true,
    });
  });
  tearDown(() => kOnlineVoiceEnabled = false);
  for (final phrase in [
    'what is 1000 at 18 percent GST exclusive',
    'calculate GST 18% oni 1000 exclusive',
    '1000 पर 18 प्रतिशत जीएसटी जोड़ो',
    '1000 మీద 18 జీఎస్టీ లెక్కించు',
  ]) {
    testWidgets('speech → review → Confirm → GST: $phrase', (tester) async {
      final input = TestVoiceInput();
      final speaker = TestVoiceSpeaker();
      var requests = 0;
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (request, handler) {
              requests++;
              handler.resolve(
                Response(
                  requestOptions: request,
                  data: {
                    'candidates': [
                      {
                        'content': {
                          'parts': [
                            {
                              'functionCall': {
                                'name': 'calculate_gst',
                                'args': {
                                  'amount': 1000,
                                  'gstRate': 18,
                                  'mode': 'exclusive',
                                },
                              },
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
      final service = VoiceActionService(
        dio: dio,
        apiKey: 'test-not-a-real-key',
      );
      var navigations = 0;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => VoiceSheet(
                      input: input,
                      autoStart: true,
                      speaker: speaker,
                      geminiService: service,
                    ),
                  ),
                  child: const Text('Open assistant'),
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/tools/gst',
            builder: (context, state) {
              navigations++;
              return GstCalculatorScreen(
                initialParams: Map<String, dynamic>.from(state.extra as Map),
              );
            },
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp.router(
          theme: MonovaTheme.build(Brightness.light),
          routerConfig: router,
        ),
      );
      await tester.tap(find.text('Open assistant'));
      // The listening indicator animates continuously until the final transcript.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byIcon(Icons.graphic_eq), findsOneWidget);
      input.emit!(phrase, true);
      await tester.pumpAndSettle();
      expect(find.text('Check'), findsNothing);
      expect(requests, phrase.contains(' oni ') ? 0 : 1);
      expect(navigations, 0, reason: 'No action before review confirmation');
      final telugu = phrase.contains('జీఎస్టీ');
      expect(find.text(telugu ? 'మొత్తం: 1000' : 'amount: 1000'), findsOneWidget);
      final confirm = find.text(telugu ? 'నిర్ధారించు' : 'Confirm');
      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(navigations, 1);
      expect(find.byType(GstCalculatorScreen), findsOneWidget);
      expect(find.textContaining('1,180'), findsWidgets);
      expect(speaker.replies.length, lessThanOrEqualTo(1));
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
    });
  }
}

void main() => geminiVoiceIntegrationTests();
