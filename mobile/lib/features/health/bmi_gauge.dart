import 'package:material_ui/material_ui.dart';

import '../../core/health_assessment.dart';

/// A colour bar for the WHO bands with a marker at the user's BMI. Drawn directly, no chart package.
class BmiGauge extends StatelessWidget {
  const BmiGauge({super.key, required this.bmi});

  final double bmi;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      width: double.infinity,
      child: CustomPaint(painter: _GaugePainter(bmi.clamp(15, 40).toDouble())),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.value);

  final double value;

  static const _min = 15.0;
  static const _max = 40.0;

  // Bands from the WHO scale, with the colours used across the app.
  static const _bands = <(double, Color)>[
    (18.5, Color(0xFF4DB6E8)), // under weight
    (25, Color(0xFF2EB872)), // healthy
    (30, Color(0xFFF2C94C)), // overweight
    (_max, Color(0xFFEB5757)), // obese
  ];

  double _x(double bmi, double width) => (bmi - _min) / (_max - _min) * width;

  @override
  void paint(Canvas canvas, Size size) {
    const barTop = 14.0;
    const barHeight = 14.0;
    var start = _min;
    for (final (end, color) in _bands) {
      final x0 = _x(start, size.width);
      final x1 = _x(end, size.width);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(x0, barTop, x1, barTop + barHeight), const Radius.circular(4)),
        Paint()..color = color,
      );
      start = end;
    }
    // Marker for the user's BMI.
    final mx = _x(value, size.width);
    final marker = Paint()..color = const Color(0xFF1F2937);
    canvas.drawPath(
      Path()
        ..moveTo(mx, barTop - 2)
        ..lineTo(mx - 6, 2)
        ..lineTo(mx + 6, 2)
        ..close(),
      marker,
    );
    canvas.drawCircle(Offset(mx, barTop + barHeight / 2), 6, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(mx, barTop + barHeight / 2), 4, marker);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) => old.value != value;
}

/// The colour for a WHO category, used on the result card and its label.
Color categoryColor(BmiCategory c) => switch (c) {
      BmiCategory.underWeight => const Color(0xFF4DB6E8),
      BmiCategory.normal => const Color(0xFF2EB872),
      BmiCategory.overWeight => const Color(0xFFF2C94C),
      BmiCategory.obeseI || BmiCategory.obeseII => const Color(0xFFEB5757),
    };
