import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../shared/calendar_nav.dart';

import 'ambient.dart';
import 'i18n.dart';
import 'theme.dart';

/// Shared look for every calculator: a plain page with a centred title and back arrow, big numbers,
/// sliders for amounts and terms, one summary card, a donut chart for the breakdown, stat tiles,
/// and one full-width button. Logic stays in the core files; these widgets only show it.

class CalcPage extends StatelessWidget {
  const CalcPage({super.key, required this.title, required this.children, this.bottom, this.actions, this.maxWidth});

  final String title;
  final List<Widget> children;
  final Widget? bottom;
  final List<Widget>? actions;

  /// Keeps the content to a comfortable reading width on wide screens (web, tablets). Null means full width.
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Scaffold(
      backgroundColor: c.base,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: MonovaPageTitle(title, style: TextStyle(fontWeight: FontWeight.w800, color: c.ink)),
        actions: actions,
      ),
      bottomNavigationBar: bottom == null
          ? null
          : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: bottom)),
      body: Stack(
        children: [
          Positioned.fill(child: AmbientBackground(colors: c)),
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth ?? double.infinity),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A card with frosted glass fill, a soft border and rounded corners. Every calculator section uses it.
class CalcCard extends StatelessWidget {
  const CalcCard({super.key, required this.child, this.title, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final String? title;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: padding,
      decoration: BoxDecoration(
        color: c.glassFill,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      // The Material layer sits inside the decoration, so switches and list tiles in the card paint correctly.
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title != null) ...[
              Text(title!, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: c.ink)),
              const SizedBox(height: 10),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// A tappable box that shows a date. Tapping opens the date picker, so no Day / Month / Year dropdowns are needed.
class CalcDateField extends StatelessWidget {
  const CalcDateField({super.key, required this.label, required this.value, required this.onChanged, this.firstYear = 1900, this.clearable = false});

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final int firstYear;
  final bool clearable;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final text = value == null ? tr('calc_tap_choose') : '${value!.day.toString().padLeft(2, '0')}/${value!.month.toString().padLeft(2, '0')}/${value!.year}';
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final picked = await pickDate(
          context: context,
          initialDate: value ?? DateTime.now(),
          firstDate: DateTime(firstYear),
          lastDate: DateTime.now().add(const Duration(days: 365 * 80)),
        );
        if (picked != null) onChanged(DateTime(picked.year, picked.month, picked.day));
      },
      child: InputDecorator(
        decoration: InputDecoration(
          label: MonovaFieldLabel(label),
          isDense: true,
          suffixIcon: clearable && value != null
              ? IconButton(icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => onChanged(null))
              : Icon(Icons.calendar_month_rounded, color: c.accentStart),
        ),
        child: Text(text, style: TextStyle(color: value == null ? c.muted : c.ink, fontSize: 16, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

/// Two or three options as a pill switch, for a unit or a mode (for example months or years).
class CalcSwitch<T> extends StatelessWidget {
  const CalcSwitch({super.key, required this.value, required this.options, required this.onChanged});

  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.base, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
      child: Wrap(
        alignment: WrapAlignment.center,
        runSpacing: 4,
        children: [
          for (final o in options)
            GestureDetector(
              onTap: () => onChanged(o.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: o.$1 == value ? c.accentStart : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(o.$2, style: TextStyle(color: o.$1 == value ? c.onAccent : c.ink, fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ),
        ],
      ),
    );
  }
}

/// A big number that the user can type, with a currency prefix. Used for the main amount.
class CalcBigInput extends StatelessWidget {
  const CalcBigInput({super.key, required this.controller, required this.label, this.prefix = '₹ ', this.onChanged});

  final TextEditingController controller;
  final String label;
  final String prefix;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
          TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: c.ink),
            decoration: InputDecoration(border: InputBorder.none, prefixText: prefix, prefixStyle: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: c.ink)),
            onChanged: (_) => onChanged?.call(),
          ),
        ],
      ),
    );
  }
}

/// A slider with its label and current value shown big, and the minimum and maximum under it.
class CalcSlider extends StatelessWidget {
  const CalcSlider({
    super.key,
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
    this.minLabel = '',
    this.maxLabel = '',
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String minLabel;
  final String maxLabel;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(valueText, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.ink)),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: c.accentStart,
              inactiveTrackColor: c.border,
              thumbColor: Colors.white,
              overlayColor: c.accentStart.withValues(alpha: 0.12),
              trackHeight: 6,
            ),
            child: Slider(value: value.clamp(min, max), min: min, max: max, divisions: divisions, onChanged: onChanged),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(minLabel, style: TextStyle(color: c.muted, fontSize: 12))),
              const SizedBox(width: 8),
              Flexible(child: Text(maxLabel, textAlign: TextAlign.end, style: TextStyle(color: c.muted, fontSize: 12))),
            ],
          ),
        ],
      ),
    );
  }
}

/// The summary card that shows a few numbers in a column, with the important one large at the top.
class CalcSummaryCard extends StatelessWidget {
  const CalcSummaryCard({super.key, required this.title, required this.rows, this.highlight});

  final String title;
  final List<(String, String)> rows;
  final (String, String)? highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: c.ink)),
          const SizedBox(height: 10),
          if (highlight != null) ...[
            CalcHeroTile(label: highlight!.$1, value: highlight!.$2),
            const SizedBox(height: 10),
          ],
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text(r.$1, style: TextStyle(color: c.muted)),
                    Text(r.$2, style: TextStyle(fontWeight: FontWeight.w700, color: c.ink)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A gradient tile with a small label and a big value. Used for the headline number (for example the EMI).
class CalcHeroTile extends StatelessWidget {
  const CalcHeroTile({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: c.hero, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: c.onAccent.withValues(alpha: 0.9), fontWeight: FontWeight.w700, letterSpacing: 0.3)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(color: c.onAccent, fontSize: 30, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

/// Small tiles in a grid, two per row: a label on top and a value below.
class CalcStatGrid extends StatelessWidget {
  const CalcStatGrid({super.key, required this.items});

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return LayoutBuilder(builder: (context, box) {
      final tileWidth = box.maxWidth < MediaQuery.textScalerOf(context).scale(320)
          ? box.maxWidth
          : (box.maxWidth - 12) / 2;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final item in items)
            Container(
              width: tileWidth,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.$1, style: TextStyle(color: c.muted, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(item.$2, style: TextStyle(color: c.ink, fontSize: 17, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
        ],
      );
    });
  }
}

/// A ring split into coloured parts, with a total in the middle and a legend under it.
class CalcDonut extends StatelessWidget {
  const CalcDonut({super.key, required this.parts, required this.centerLabel, required this.centerValue, this.size = 220, this.showLegend = true});

  final double size;
  final bool showLegend;

  /// (value, colour, label). Parts with zero value are left out of the ring.
  final List<(double, Color, String)> parts;
  final String centerLabel;
  final String centerValue;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final total = parts.fold<double>(0, (s, p) => s + p.$1);
    return Column(
      children: [
        SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _DonutPainter(parts: parts, track: c.border),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(centerLabel, style: TextStyle(color: c.muted, fontSize: size < 180 ? 11 : 13)),
                  const SizedBox(height: 2),
                  Text(centerValue, style: TextStyle(color: c.ink, fontSize: size < 180 ? 15 : 22, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ),
        ),
        if (showLegend) ...[
          const SizedBox(height: 12),
          Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            for (final p in parts)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 12, height: 12, decoration: BoxDecoration(color: p.$2, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text(
                    total <= 0 ? '${p.$3} 0' : '${p.$3} ${(p.$1 / total * 100).toStringAsFixed(0)}%',
                    style: TextStyle(color: c.ink, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
          ],
        ),
        ],
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.parts, required this.track});

  final List<(double, Color, String)> parts;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 22.0;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2);
    final base = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcRect, 0, math.pi * 2, false, base);

    final total = parts.fold<double>(0, (s, p) => s + p.$1);
    if (total <= 0) return;
    var start = -math.pi / 2;
    for (final p in parts) {
      if (p.$1 <= 0) continue;
      final sweep = p.$1 / total * math.pi * 2;
      final paint = Paint()
        ..color = p.$2
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(arcRect, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.parts != parts || old.track != track;
}

/// The one main action at the bottom of a calculator page.
class CalcButton extends StatelessWidget {
  const CalcButton({super.key, required this.label, required this.onTap, this.outlined = false});

  final String label;
  final VoidCallback? onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: double.infinity, minHeight: 54),
      child: outlined
          ? OutlinedButton(
              onPressed: onTap,
              style: OutlinedButton.styleFrom(foregroundColor: c.accentStart, side: BorderSide(color: c.accentStart), shape: const StadiumBorder()),
              child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            )
          : FilledButton(
              onPressed: onTap,
              style: FilledButton.styleFrom(backgroundColor: c.accentStart, foregroundColor: c.onAccent, shape: const StadiumBorder()),
              child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
    );
  }
}

/// A large tappable card for choosing one option, with an icon, a title and a short line.
class CalcChoiceCard extends StatelessWidget {
  const CalcChoiceCard({super.key, required this.icon, required this.title, required this.text, required this.onTap});

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
        child: Row(
          children: [
            CircleAvatar(radius: 24, backgroundColor: c.accentStart.withValues(alpha: 0.15), child: Icon(icon, color: c.accentStart)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.ink)),
                  const SizedBox(height: 2),
                  Text(text, style: TextStyle(color: c.muted, fontSize: 13)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.muted),
          ],
        ),
      ),
    );
  }
}
