import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/panchang/festivals/engine.dart';
import 'package:monova_app/core/panchang/festivals/rules.dart';
import 'package:monova_app/core/voice/voice_parser.dart';
import 'package:monova_app/core/voice/voice_world.dart';

void main() {
  final today = DateTime(2026, 12, 16);

  group('parsing', () {
    test('festivals asked for this month are a festival query for the month', () {
      final c = parseVoice('festivals this month', today: today);
      expect(c.action, VoiceAction.festivalQuery);
      expect(c.monthOnly, isTrue);
    });

    test('a bare "festivals" is a festival query for the next 60 days, not a screen', () {
      final c = parseVoice('festivals', today: today);
      expect(c.action, VoiceAction.festivalQuery);
      expect(c.monthOnly, isFalse);
    });

    test('"open festivals" still opens the Hindu calendar screen', () {
      final c = parseVoice('open festivals', today: today);
      expect(c.action, VoiceAction.openScreen);
      expect(c.route, '/tools/calendar');
    });

    test('the time in a city is a world-time query with the city name', () {
      final c = parseVoice('what is the time in New York', today: today);
      expect(c.action, VoiceAction.worldTimeQuery);
      expect(c.cityText, 'New York');
    });

    test('the time in a Telugu city name is understood', () {
      final c = parseVoice('న్యూయార్క్ లో సమయం ఎంత', today: today);
      expect(c.action, VoiceAction.worldTimeQuery);
      expect(c.cityText, 'న్యూయార్క్');
    });

    test('"time calculator" with no city still opens the screen', () {
      final c = parseVoice('time calculator', today: today);
      expect(c.action, VoiceAction.openScreen);
    });
  });

  group('cities', () {
    test('a country name maps to its zone', () {
      expect(cityZoneFor('india time')?.zone, 'Asia/Kolkata');
    });

    test('a city from the time zone database maps to its zone', () {
      expect(cityZoneFor('tokyo')?.zone, 'Asia/Tokyo');
      expect(cityZoneFor('new york')?.zone, 'America/New_York');
    });

    test('an unknown place is not guessed', () {
      expect(cityZoneFor('xyzzy town'), isNull);
    });
  });

  group('answers', () {
    test('time in New York at a fixed instant', () {
      final text = worldTimeAnswer(
        zone: 'America/New_York',
        label: 'New York',
        nowUtc: DateTime.utc(2026, 12, 16, 12, 0),
      );
      expect(text, 'Current time in New York: 07:00, Wed 16 Dec, UTC-05:00.');
    });

    test('time in India at the same instant', () {
      final text = worldTimeAnswer(
        zone: 'Asia/Kolkata',
        label: 'India',
        nowUtc: DateTime.utc(2026, 12, 16, 12, 0),
      );
      expect(text, 'Current time in India: 17:30, Wed 16 Dec, UTC+05:30.');
    });

    test('festival answer lists the given festivals and says the dates are approximate', () {
      final rule = festivalRules.first;
      final fixed = [
        FestivalOccurrence(
          rule: rule,
          civilDate: DateTime.utc(2026, 12, 25),
          observanceTime: DateTime.utc(2026, 12, 25, 1),
          tithi: 1,
          monthName: 'Pausha',
          adhika: false,
          kshaya: false,
          ambiguous: false,
        ),
      ];
      final text = festivalAnswer(today: today, monthOnly: true, occurrences: fixed);
      expect(text, startsWith('Festivals'));
      expect(text, contains('25 Dec: ${rule.name}'));
      expect(text, contains('approximate'));
    });

    test('festival answer with no festivals says so', () {
      final text = festivalAnswer(today: today, monthOnly: true, occurrences: const []);
      expect(text, contains('no festivals found'));
    });
  });
}
