import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';

/// Let names and due dates determine the height, including at large text sizes.
class DashboardCardStrip extends StatelessWidget {
  const DashboardCardStrip({
    super.key,
    required this.cards,
    required this.onOpen,
  });

  final List<CardItem> cards;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 12,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final card in cards) _tile(context, card)],
      ),
    );
  }

  Widget _tile(BuildContext context, CardItem card) {
    final c = context.monova;
    final warn = card.utilizationPercent >= 70;
    return SizedBox(
      width: 230,
      child: MonovaCard(
        onTap: onOpen,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.raised, c.border],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Text(
              '${card.name}  ••${card.last4}',
              style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
            ),
            ProgressBar(
              value: card.utilizationPercent,
              color: warn ? c.warning : c.accentStart,
            ),
            Text(
              trf('home_card_used_due', {
                'pct': card.utilizationPercent.toStringAsFixed(0),
                'date': dayShort(card.nextDueDate),
              }),
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
