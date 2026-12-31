import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/voice/app_screens.dart';
import 'package:monova_app/core/voice/local_commands.dart';
import 'package:monova_app/core/voice/voice_input.dart';
import 'package:monova_app/features/ledger/ledger_screens.dart';
import 'package:monova_app/features/voice/voice_sheet.dart';

import '../../features/gemini_voice_integration_test.dart'
    show TestVoiceInput, TestVoiceSpeaker;

void main() {
  test('personal drafts leave date and time for review', () {
    expect(personalDraft('add reminder pay rent'), (
      route: '/reminders',
      value: 'pay rent',
    ));
    expect(personalDraft('add Satya birthday'), (
      route: '/birthdays',
      value: 'Satya',
    ));
    expect(personalDraft('delete birthday'), isNull);
  });
  test('open each registered screen by full name', () {
    for (final (title, path, _) in appScreens) {
      expect(spokenScreen('open $title'), path, reason: title);
    }
    expect(spokenScreen('delete accounts'), isNull);
  });
  test('speech locales and translated labels', () {
    for (final lang in AppLang.values) {
      expect(speechLocaleFor(lang.code), '${lang.code}-IN');
      expect(
        spokenScreen('open ${translatedLabel("nav_backup", lang)}'),
        '/backup',
        reason: lang.code,
      );
    }
  });
  test('customer names keep script and word order', () {
    for (final phrase in [
      'add Satya customer',
      'add customer Satya',
      'create a customer named Satya',
      'ग्राहक Satya जोड़ो',
      'Satya కస్టమర్ చేర్చు',
      'Satya வாடிக்கையாளர் சேர்',
      'Satya ಗ್ರಾಹಕ ಸೇರಿಸಿ',
      'Satya ഉപഭോക്താവ് ചേർക്കുക',
      'Satya গ্রাহক যোগ করুন',
      'Satya ग्राहक जोडा',
      'Satya ગ્રાહક ઉમેરો',
      'Satya ਗਾਹਕ ਜੋੜੋ',
      'Satya ଗ୍ରାହକ ଯୋଡନ୍ତୁ',
      'Satya گاہک شامل کریں',
      'Satya গ্ৰাহক যোগ কৰক',
    ]) {
      expect(partyDraft(phrase), (
        name: 'Satya',
        supplier: false,
      ), reason: phrase);
    }
    expect(partyDraft('add vendor Sri Rao'), (name: 'Sri Rao', supplier: true));
    expect(partyDraft('సత్య కస్టమర్ జోడించు')?.name, 'సత్య');
    expect(partyDraft('add customer Ravi 500'), isNull);
    expect(partyDraft('add customer bill'), isNull);
  });
  testWidgets('add Satya customer opens editable account form offline', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: VoiceSheet(
              input: TestVoiceInput(),
              speaker: TestVoiceSpeaker(),
            ),
          ),
        ),
        GoRoute(
          path: '/ledger',
          builder: (_, state) => LedgerScreen(
            loadAccounts: () async => [],
            draftName: (state.extra as Map)['draftName'] as String,
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp.router(
        theme: MonovaTheme.build(Brightness.light),
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'add Satya customer');
    await tester.ensureVisible(find.text('Check'));
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    expect(find.byType(LedgerScreen), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Satya'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
  });
}
