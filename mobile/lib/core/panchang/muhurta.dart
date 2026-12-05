/// Muhurtas (inauspicious and auspicious periods) from the day's sunrise and sunset.
///
/// Rahu Kalam, Yamagandam and Gulika Kalam split the daytime into eight equal parts. The part is fixed by the
/// weekday (table below, using the usual 1-based part numbers). Abhijit is the eighth of fifteen daytime parts.
/// Brahma Muhurtham is 96 to 48 minutes before sunrise.
///
/// Tables are the standard published ones. The alternative Gulika convention used in a few traditions is a
/// regional option for the profile layer (P5), not a default here.
class Muhurta {
  const Muhurta({required this.name, required this.start, required this.end});

  final String name;
  final DateTime start;
  final DateTime end;
}

class Muhurtas {
  Muhurtas._();

  /// Part numbers (1–8) by weekday index, where 0 is Sunday.
  static const _rahuPart = [8, 2, 7, 5, 6, 4, 3];
  static const _yamaPart = [5, 4, 3, 2, 1, 7, 6];
  static const _gulikaPart = [7, 6, 5, 4, 3, 2, 1];

  /// Builds the muhurtas for a day. [weekday] is 0 for Sunday through 6 for Saturday.
  static Map<String, Muhurta> forDay({required DateTime sunrise, required DateTime sunset, required int weekday}) {
    final dayUs = sunset.difference(sunrise).inMicroseconds;
    final part = dayUs / 8.0;
    Muhurta partOf(String name, int n) => Muhurta(
          name: name,
          start: sunrise.add(Duration(microseconds: (part * (n - 1)).round())),
          end: sunrise.add(Duration(microseconds: (part * n).round())),
        );

    final fifteenth = dayUs / 15.0;
    return {
      'Rahu Kalam': partOf('Rahu Kalam', _rahuPart[weekday]),
      'Yamagandam': partOf('Yamagandam', _yamaPart[weekday]),
      'Gulika Kalam': partOf('Gulika Kalam', _gulikaPart[weekday]),
      'Abhijit Muhurtham': Muhurta(
        name: 'Abhijit Muhurtham',
        start: sunrise.add(Duration(microseconds: (fifteenth * 7).round())),
        end: sunrise.add(Duration(microseconds: (fifteenth * 8).round())),
      ),
      'Brahma Muhurtham': Muhurta(
        name: 'Brahma Muhurtham',
        start: sunrise.subtract(const Duration(minutes: 96)),
        end: sunrise.subtract(const Duration(minutes: 48)),
      ),
    };
  }
}
