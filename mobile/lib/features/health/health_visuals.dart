import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/i18n.dart';

/// Body areas the user can tap on the body map. Self-reported only, never measured.
const bodyMapAreas = <(String, IconData)>[
  ('Chest', Icons.favorite_border_rounded),
  ('Arms', Icons.back_hand_outlined),
  ('Belly', Icons.circle_outlined),
  ('Hips', Icons.airline_seat_legroom_normal_rounded),
  ('Thighs', Icons.directions_walk_rounded),
];

/// Display text for a body area id from [bodyMapAreas].
String areaLabel(String name) => switch (name) {
      'Chest' => tr('health_area_chest'),
      'Arms' => tr('health_area_arms'),
      'Belly' => tr('health_area_belly'),
      'Hips' => tr('health_area_hips'),
      'Thighs' => tr('health_area_thighs'),
      _ => name,
    };

/// A simple body map: tap the areas where you notice extra fat. Chosen areas turn orange.
class BodyMapPicker extends StatelessWidget {
  const BodyMapPicker({super.key, required this.selected, required this.onToggle});

  final Set<String> selected;
  final void Function(String area) onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: [
        for (final (name, icon) in bodyMapAreas)
          _AreaTile(
            label: areaLabel(name),
            icon: icon,
            selected: selected.contains(name),
            color: c,
            onTap: () => onToggle(name),
          ),
      ],
    );
  }
}

class _AreaTile extends StatelessWidget {
  const _AreaTile({required this.label, required this.icon, required this.selected, required this.color, required this.onTap});

  final String label;
  final IconData icon;
  final bool selected;
  final MonovaColors color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const highlight = Color(0xFFF2994A);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        width: 96,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? highlight.withValues(alpha: 0.2) : color.glassFill,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? highlight : color.border, width: selected ? 2 : 1),
        ),
        child: Column(
          children: [
            Icon(icon, color: selected ? highlight : color.muted, size: 26),
            const SizedBox(height: 6),
            Text(label, style: TextStyle(color: color.ink, fontWeight: selected ? FontWeight.w800 : FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

/// A horizontal bar with a marker, for example a value within a healthy range.
class BarMeter extends StatelessWidget {
  const BarMeter({super.key, required this.value, required this.min, required this.max, this.goodFrom, this.goodTo, this.color});

  final double value;
  final double min;
  final double max;

  /// The healthy part of the bar, drawn in green when given.
  final double? goodFrom;
  final double? goodTo;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final v = value.clamp(min, max).toDouble();
    final pos = (v - min) / (max - min);
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final gFrom = goodFrom == null ? null : ((goodFrom! - min) / (max - min)) * w;
      final gTo = goodTo == null ? null : ((goodTo! - min) / (max - min)) * w;
      return SizedBox(
        height: 26,
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Container(height: 10, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(6))),
            if (gFrom != null && gTo != null)
              Positioned(
                left: gFrom,
                width: gTo - gFrom,
                child: Container(height: 10, decoration: BoxDecoration(color: const Color(0xFF2EB872).withValues(alpha: 0.55), borderRadius: BorderRadius.circular(6))),
              ),
            Positioned(
              left: (pos * w - 8).clamp(0, w - 16),
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(color: color ?? c.accentStart, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
              ),
            ),
          ],
        ),
      );
    });
  }
}

/// A round progress ring with a number in the middle.
class ScoreRing extends StatelessWidget {
  const ScoreRing({super.key, required this.fraction, required this.center, required this.label, this.color});

  final double fraction; // 0 to 1
  final String center;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      children: [
        SizedBox(
          width: 92,
          height: 92,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: fraction.clamp(0, 1).toDouble(),
                  strokeWidth: 9,
                  backgroundColor: c.border,
                  color: color ?? c.accentStart,
                ),
              ),
              Text(center, style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 18)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(label, textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 12)),
      ],
    );
  }
}

/// One weekly goal with a progress bar. [done] of [target].
class GoalRow extends StatelessWidget {
  const GoalRow({super.key, required this.label, required this.done, required this.target, required this.unit});

  final String label;
  final int done;
  final int target;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final fraction = target == 0 ? 0.0 : (done / target).clamp(0, 1).toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: TextStyle(color: c.ink, fontWeight: FontWeight.w600))),
              Text(trf('health_progress_of', {'done': done, 'target': target, 'unit': unit}), style: TextStyle(color: c.muted, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: fraction, minHeight: 8, backgroundColor: c.border, color: c.accentStart),
          ),
        ],
      ),
    );
  }
}
