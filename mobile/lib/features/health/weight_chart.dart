import 'package:material_ui/material_ui.dart';

import '../../core/health_history.dart';
import '../../core/theme.dart';
import '../../core/i18n.dart';

/// A simple line chart of weight over time, drawn without any chart package.
/// Shows nothing useful with fewer than two checks, so it shows a short note instead.
class WeightChart extends StatelessWidget {
  const WeightChart({super.key, required this.entries});

  final List<HealthEntry> entries;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    if (entries.length < 2) {
      return Text(tr('health_chart_after_two'), style: TextStyle(color: c.muted, fontSize: 12));
    }
    final ordered = [...entries]..sort((a, b) => a.savedAt.compareTo(b.savedAt));
    return SizedBox(
      height: 140,
      width: double.infinity,
      child: CustomPaint(
        painter: _WeightPainter(
          weights: [for (final e in ordered) e.weightKg],
          line: c.accentStart,
          grid: c.border,
          label: c.muted,
        ),
      ),
    );
  }
}

class _WeightPainter extends CustomPainter {
  _WeightPainter({required this.weights, required this.line, required this.grid, required this.label});

  final List<double> weights;
  final Color line;
  final Color grid;
  final Color label;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 28.0;
    final lo = weights.reduce((a, b) => a < b ? a : b);
    final hi = weights.reduce((a, b) => a > b ? a : b);
    final span = (hi - lo) == 0 ? 1.0 : hi - lo;
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    canvas.drawLine(Offset(pad, pad), Offset(pad, size.height - pad), gridPaint);
    canvas.drawLine(Offset(pad, size.height - pad), Offset(size.width, size.height - pad), gridPaint);

    final points = <Offset>[];
    for (var i = 0; i < weights.length; i++) {
      final x = pad + (size.width - pad) * (weights.length == 1 ? 0 : i / (weights.length - 1));
      final y = (size.height - pad) - (size.height - 2 * pad) * ((weights[i] - lo) / span);
      points.add(Offset(x, y));
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
    final dot = Paint()..color = line;
    for (final p in points) {
      canvas.drawCircle(p, 3.5, dot);
    }
    _text(canvas, '${hi.toStringAsFixed(1)} kg', const Offset(0, 0));
    _text(canvas, '${lo.toStringAsFixed(1)} kg', Offset(0, size.height - pad - 12));
  }

  void _text(Canvas canvas, String s, Offset at) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(color: label, fontSize: 11)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(covariant _WeightPainter old) => old.weights != weights || old.line != line;
}
