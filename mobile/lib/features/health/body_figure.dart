import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';

/// Body areas on the figure. Self-reported only, never measured. Names match the rest of the health check.
const figureAreas = <String>['Chest', 'Arms', 'Belly', 'Hips', 'Thighs'];

/// The figure is drawn in a 200 by 420 box. Each area is a rounded rectangle in that box.
const _figureW = 200.0;
const _figureH = 420.0;

final Map<String, List<RRect>> _areaShapes = {
  'Chest': [RRect.fromLTRBR(62, 92, 138, 150, const Radius.circular(22))],
  'Arms': [
    RRect.fromLTRBR(24, 96, 56, 226, const Radius.circular(16)),
    RRect.fromLTRBR(144, 96, 176, 226, const Radius.circular(16)),
  ],
  'Belly': [RRect.fromLTRBR(68, 152, 132, 214, const Radius.circular(22))],
  'Hips': [RRect.fromLTRBR(60, 214, 140, 262, const Radius.circular(20))],
  'Thighs': [
    RRect.fromLTRBR(66, 262, 98, 346, const Radius.circular(16)),
    RRect.fromLTRBR(102, 262, 134, 346, const Radius.circular(16)),
  ],
};

/// The figure's outline shapes (head, torso, arms, legs). Drawn behind the highlighted areas.
List<Path> _outline() {
  final head = Path()..addOval(Rect.fromCircle(center: const Offset(100, 42), radius: 26));
  final neck = RRect.fromLTRBR(90, 66, 110, 92, const Radius.circular(6));
  final torso = RRect.fromLTRBR(58, 86, 142, 264, const Radius.circular(30));
  final armL = RRect.fromLTRBR(22, 92, 58, 232, const Radius.circular(18));
  final armR = RRect.fromLTRBR(142, 92, 178, 232, const Radius.circular(18));
  final legL = RRect.fromLTRBR(64, 256, 100, 404, const Radius.circular(18));
  final legR = RRect.fromLTRBR(100, 256, 136, 404, const Radius.circular(18));
  Path p(RRect r) => Path()..addRRect(r);
  return [head, p(neck), p(torso), p(armL), p(armR), p(legL), p(legR)];
}

/// A simple human figure. Tap the areas where you notice extra fat when [onToggle] is given.
/// Chosen areas are coloured, and [heat] shows how strongly each one is marked (0 to 1).
class BodyFigure extends StatelessWidget {
  const BodyFigure({super.key, required this.selected, this.onToggle, this.height = 300});

  final Set<String> selected;
  final void Function(String area)? onToggle;
  final double height;

  String? _areaAt(Offset local, double scale) {
    final p = Offset(local.dx / scale, local.dy / scale);
    for (final entry in _areaShapes.entries) {
      for (final r in entry.value) {
        if (r.contains(p)) return entry.key;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return LayoutBuilder(builder: (context, _) {
      final scale = height / _figureH;
      final width = _figureW * scale;
      final figure = SizedBox(
        width: width,
        height: height,
        child: CustomPaint(painter: _FigurePainter(selected: selected, colors: c, scale: scale)),
      );
      if (onToggle == null) return Center(child: figure);
      return Center(
        child: GestureDetector(
          onTapUp: (d) {
            final area = _areaAt(d.localPosition, scale);
            if (area != null) onToggle!(area);
          },
          child: figure,
        ),
      );
    });
  }
}

class _FigurePainter extends CustomPainter {
  _FigurePainter({required this.selected, required this.colors, required this.scale});

  final Set<String> selected;
  final MonovaColors colors;
  final double scale;

  static const _heat = Color(0xFFF2994A);
  static const _hot = Color(0xFFEB5757);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(scale);
    final outline = Paint()..color = colors.border.withValues(alpha: 0.9);
    final edge = Paint()
      ..color = colors.muted.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final p in _outline()) {
      canvas.drawPath(p, outline);
      canvas.drawPath(p, edge);
    }

    for (final area in selected) {
      final shapes = _areaShapes[area];
      if (shapes == null) continue;
      final fill = Paint()
        ..shader = const LinearGradient(colors: [_heat, _hot], begin: Alignment.topCenter, end: Alignment.bottomCenter)
            .createShader(const Rect.fromLTWH(0, 80, 200, 280));
      for (final r in shapes) {
        canvas.drawRRect(r, fill);
        canvas.drawRRect(
          r,
          Paint()
            ..color = _hot
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FigurePainter old) => old.selected != selected || old.scale != scale;
}
