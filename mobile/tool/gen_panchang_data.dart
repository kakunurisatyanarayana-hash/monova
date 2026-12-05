// Writes the offline festival archives used by the Hindu calendar.
//
// Run from the mobile folder after any change to lib/core/panchang or festivals/rules.dart:
//   dart run tool/gen_panchang_data.dart 2025 2026 2027
// Output: assets/panchang/festivals_hyderabad_<year>.json
//
// The app checks the rules fingerprint in each file and recalculates if it does not match, so a stale file is never shown.
import 'dart:io';

import 'package:monova_app/core/panchang/daily.dart';
import 'package:monova_app/core/panchang/festivals/archive.dart';

const _hyderabad = PanchangLocation(
  name: 'Hyderabad',
  latDeg: 17.385,
  lonDeg: 78.4867,
  utcOffset: Duration(hours: 5, minutes: 30),
);

void main(List<String> args) {
  final years = args.isEmpty ? [2025, 2026, 2027, 2028, 2029, 2030] : args.map(int.parse).toList();
  Directory('assets/panchang').createSync(recursive: true);
  for (final y in years) {
    final sw = Stopwatch()..start();
    final json = FestivalArchive.encodeYear(year: y, location: _hyderabad);
    File(FestivalArchive.assetPath(y)).writeAsStringSync('$json\n');
    stdout.writeln('wrote ${FestivalArchive.assetPath(y)} in ${sw.elapsedMilliseconds} ms');
  }
}
