import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/ui/profile_avatar.dart';

void main() {
  test('the letter comes from the first letter of the name, in capitals', () {
    expect(ProfileAvatar.initialOf('ravi kumar'), 'R');
    expect(ProfileAvatar.initialOf('  satya'), 'S');
    expect(ProfileAvatar.initialOf(''), '');
    expect(ProfileAvatar.initialOf('   '), '');
  });

  testWidgets('no name and no photo shows a person icon, never a question mark', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: MonovaTheme.build(Brightness.light),
      home: const Scaffold(body: ProfileAvatar(name: '')),
    ));
    expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    expect(find.text('?'), findsNothing);
  });

  testWidgets('a name shows its first letter', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: MonovaTheme.build(Brightness.light),
      home: const Scaffold(body: ProfileAvatar(name: 'priya')),
    ));
    expect(find.text('P'), findsOneWidget);
  });

  testWidgets('a damaged photo falls back to the letter instead of failing', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: MonovaTheme.build(Brightness.light),
      home: const Scaffold(body: ProfileAvatar(name: 'ravi', photo: '!!not base64!!')),
    ));
    expect(find.text('R'), findsOneWidget);
  });
}
