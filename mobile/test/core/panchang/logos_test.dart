import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/panchang/festivals/logos.dart';
import 'package:monova_app/features/tools/panchang_calendar_screen.dart';

void main() {
  testWidgets('every festival logo parses and draws without errors', (tester) async {
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);

    const ids = [
      'maha_shivaratri', 'vaikuntha_ekadashi', 'ram_navami', 'janmashtami', 'deepavali', 'holi',
      'christmas', 'eid_al_fitr', 'guru_nanak_jayanti', 'onam', 'varalakshmi_vratam', 'unknown_festival',
    ];
    for (final id in ids) {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Center(child: FestivalLogo(id: id, size: 40, color: Colors.teal))),
      ));
      await tester.pump();
      expect(find.byType(FestivalLogo), findsOneWidget, reason: id);
    }
    expect(errors, isEmpty, reason: errors.map((e) => e.exceptionAsString()).join('\n'));
  });
}
