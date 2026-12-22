import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/voice/app_screens.dart';
import 'package:monova_app/core/voice/assistant_model.dart';
import 'package:monova_app/core/voice/voice_parser.dart';

void main() {
  test('every screen the assistant can open has a route in the app router', () {
    final router = File('lib/app/router.dart').readAsStringSync();
    for (final (label, route, _) in appScreens) {
      expect(router.contains("path: '$route'"), isTrue, reason: '$label ($route) is not in lib/app/router.dart');
    }
  });

  test('every user-facing static route in the router is in the catalogue', () {
    // Sign-in, setup and the root splash page are not voice destinations.
    // /quick-add and /voice are home-screen widget entries: they open a sheet, not a page to browse to.
    const notUserFacing = {'/', '/auth', '/setup', '/sign-up', '/quick-add', '/voice'};
    final router = File('lib/app/router.dart').readAsStringSync();
    final catalogued = {for (final (_, route, _) in appScreens) route};
    final staticRoutes = [
      for (final m in RegExp(r"path: '(/[^']*)'").allMatches(router))
        if (!m.group(1)!.contains(':') && !notUserFacing.contains(m.group(1))) m.group(1)!,
    ];
    expect(staticRoutes, isNotEmpty);
    for (final route in staticRoutes) {
      expect(catalogued, contains(route), reason: '$route is in the router but not in app_screens.dart');
    }
  });

  test('a screen name opens its screen', () {
    expect(findAppScreen(['hotel']), ('Billing', '/billing'));
    expect(findAppScreen(['మెనూ']), ('Menu', '/menu'));
    expect(findAppScreen(['billing']), ('Billing', '/billing'));
    expect(findAppScreen(['restaurant', 'tables']), ('Tables', '/tables'));
    expect(findAppScreen(['టేబుల్']), ('Tables', '/tables'));
    expect(findAppScreen(['home']), ('Home', '/home'));
    expect(findAppScreen(['tax']), ('Income tax', '/tools/tax'));
    expect(findAppScreen(['labour']), ('Labour', '/farm/labour'));
    expect(findAppScreen(['customers']), ('Credit book', '/ledger'));
    expect(findAppScreen(['vault']), ('Vault hub', '/vault-hub'));
  });

  test('when several screens share a word, the one matching most words wins', () {
    expect(findAppScreen(['credit', 'manager']), ('Credit manager', '/credit-manager'));
    expect(findAppScreen(['credit', 'cards']), ('Credit cards', '/cards'));
    expect(findAppScreen(['credit', 'book']), ('Credit book', '/ledger'));
    // A lone shared word goes to the earlier entry in the catalogue.
    expect(findAppScreen(['credit']), ('Credit book', '/ledger'));
  });

  test('an answer from a model is used when the model is available', () async {
    final c = await understandVoice('anything', today: DateTime(2026, 12, 1), model: _FakeModel(
      const VoiceCommand(action: VoiceAction.openScreen, route: '/tools/gst', screenLabel: 'GST calculator'),
    ));
    expect(c.route, '/tools/gst');
  });

  test('without a model, or when the model says unknown, the rules are used', () async {
    final none = await understandVoice('open rooms', today: DateTime(2026, 12, 1));
    expect(none.route, '/property');

    final unsure = await understandVoice('open rooms', today: DateTime(2026, 12, 1),
        model: _FakeModel(const VoiceCommand(action: VoiceAction.unknown)));
    expect(unsure.route, '/property');
  });
}

class _FakeModel implements AssistantModel {
  _FakeModel(this.answer);
  final VoiceCommand answer;

  @override
  Future<bool> available() async => true;

  @override
  Future<VoiceCommand?> understand(String text, DateTime today) async => answer;
}
