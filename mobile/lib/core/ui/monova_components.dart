import 'package:flutter/material.dart';

import '../theme.dart';

/// Shared building blocks for the redesign, following the Monova reference layouts:
/// one large figure, a row of small stat tiles, action buttons, segmented tabs, and flat record rows.
/// The Aurora background is not touched here: these sit on top of it.

/// The one number a screen is about, with a small label above it, such as net worth or this month's spending.
class MonovaHeroFigure extends StatelessWidget {
  const MonovaHeroFigure({super.key, required this.label, required this.value, this.color});

  final String label;
  final String value;

  /// Colour of the figure. Defaults to the accent colour.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: c.raised,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: c.muted, fontSize: 13)),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(color: color ?? c.accentStart, fontSize: 30, fontWeight: FontWeight.w800, height: 1.1),
          ),
        ],
      ),
    );
  }
}

/// A small figure in a row of three: a label and a number. Use under [MonovaHeroFigure].
class MonovaStatTile extends StatelessWidget {
  const MonovaStatTile({
    super.key,
    required this.label,
    required this.value,
    this.color,
    this.icon,
    this.onTap,
    this.wrapLabel = false,
  });

  final String label;
  final String value;
  final Color? color;

  /// Optional small icon shown before the label, in the tile's colour.
  final IconData? icon;

  /// When set, the tile opens this page and shows a chevron, so people can see it is tappable.
  final VoidCallback? onTap;

  /// Lets a long label wrap onto a second line instead of being cut off with dots.
  final bool wrapLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final tint = color ?? c.accentStart;
    final r = BorderRadius.circular(14);
    final body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: tint.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, size: 15, color: tint),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  label,
                  maxLines: wrapLabel ? 2 : 1,
                  overflow: wrapLabel ? TextOverflow.visible : TextOverflow.ellipsis,
                  style: TextStyle(color: c.muted, fontSize: 12, height: 1.25),
                ),
              ),
              if (onTap != null) Icon(Icons.chevron_right_rounded, size: 16, color: c.muted),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: color ?? c.ink, fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ],
    );
    final decoration = BoxDecoration(
      color: c.raised,
      borderRadius: r,
      border: Border.all(color: c.border),
    );
    if (onTap == null) {
      return Container(padding: const EdgeInsets.all(12), decoration: decoration, child: body);
    }
    return Material(
      color: Colors.transparent,
      borderRadius: r,
      child: InkWell(
        borderRadius: r,
        onTap: onTap,
        child: Ink(padding: const EdgeInsets.all(12), decoration: decoration, child: body),
      ),
    );
  }
}

/// The main action and the secondary actions, side by side. The first one is filled; the others are outlined.
class MonovaActionRow extends StatelessWidget {
  const MonovaActionRow({super.key, required this.primary, required this.secondary});

  final MonovaAction primary;
  final List<MonovaAction> secondary;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: FilledButton.icon(
            onPressed: primary.onPressed,
            icon: Icon(primary.icon, size: 18),
            label: Text(primary.label),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
        ),
        for (final a in secondary) ...[
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              onPressed: a.onPressed,
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: Text(a.label, overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
      ],
    );
  }
}

/// One action for [MonovaActionRow]. [onPressed] null shows the action as disabled.
class MonovaAction {
  const MonovaAction({required this.label, required this.onPressed, this.icon = Icons.add_rounded});

  final String label;
  final VoidCallback? onPressed;
  final IconData icon;
}

/// Tabs as a single pill with equal segments, such as All / Income / Spending.
class MonovaSegmentedTabs<T> extends StatelessWidget {
  const MonovaSegmentedTabs({super.key, required this.segments, required this.selected, required this.onChanged});

  final List<(T, String)> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<T>(
      showSelectedIcon: false,
      segments: [for (final (value, label) in segments) ButtonSegment<T>(value: value, label: Text(label))],
      selected: {selected},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}

/// A flat list row: a letter avatar, a title and a subtitle, and a right-aligned amount.
/// Rows are grouped inside [MonovaRecordGroup], separated by lines, not by boxes.
class MonovaRecordRow extends StatelessWidget {
  const MonovaRecordRow({
    super.key,
    required this.letter,
    required this.title,
    required this.subtitle,
    required this.amount,
    this.amountColor,
    this.onTap,
    this.trailing,
  });

  final String letter;
  final String title;
  final String subtitle;
  final String amount;
  final Color? amountColor;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return InkWell(
      onTap: onTap,
      // A soft colour when the mouse is over a row, so clickable rows are easy to see on the web.
      hoverColor: c.accentStart.withValues(alpha: 0.08),
      highlightColor: c.accentStart.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.accentStart.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
              child: Text(letter.isEmpty ? '?' : letter.toUpperCase(), style: TextStyle(color: c.accentStart, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.ink, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 12)),
                ],
              ),
            ),
            Text(amount, style: TextStyle(color: amountColor ?? c.ink, fontWeight: FontWeight.w800)),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}

/// A card that holds several [MonovaRecordRow]s, with a thin line between them.
class MonovaRecordGroup extends StatelessWidget {
  const MonovaRecordGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) rows.add(Divider(height: 1, color: c.border));
      rows.add(children[i]);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.raised,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
      ),
      child: Column(children: rows),
    );
  }
}
