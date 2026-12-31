import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/features/health/body_figure.dart';

/// Where each area sits on the figure's own 200 by 420 drawing.
const areaCentres = {
  'Chest': Offset(100, 121),
  'Arms': Offset(40, 160),
  'Belly': Offset(100, 183),
  'Hips': Offset(100, 238),
  'Thighs': Offset(82, 304),
};

void main() {
  testWidgets('tapping an area on the figure reports that area', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: MonovaTheme.build(Brightness.light),
      home: Scaffold(body: BodyFigure(selected: const {}, height: 300, onToggle: taps.add)),
    ));
    final detector = find.descendant(of: find.byType(BodyFigure), matching: find.byType(GestureDetector));
    final scale = 300 / 420;
    for (final entry in areaCentres.entries) {
      await tester.tapAt(tester.getTopLeft(detector) + entry.value * scale);
      await tester.pumpAndSettle();
    }
    expect(taps, areaCentres.keys.toList());
  });

  testWidgets('tapping outside the body does nothing', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: MonovaTheme.build(Brightness.light),
      home: Scaffold(body: BodyFigure(selected: const {}, height: 300, onToggle: taps.add)),
    ));
    final detector = find.descendant(of: find.byType(BodyFigure), matching: find.byType(GestureDetector));
    await tester.tapAt(tester.getTopLeft(detector) + const Offset(2, 2) * (300 / 420));
    await tester.pumpAndSettle();
    expect(taps, isEmpty);
  });
}
