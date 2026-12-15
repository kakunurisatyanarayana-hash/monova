import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/i18n.dart';

import '../../core/card_store.dart';
import '../../core/data_revision.dart';
import '../../core/format.dart';
import '../../core/loans.dart';
import '../../core/separate_wealth.dart';
import '../../core/theme.dart';
import '../../core/ui/monova_components.dart';

/// "Shown separately": loans and saved cards. Not part of "Your position" above.
/// Bank accounts will be added here when the app can read them.
class SeparateSectionCard extends StatefulWidget {
  const SeparateSectionCard({super.key});

  @override
  State<SeparateSectionCard> createState() => _SeparateSectionCardState();
}

class _SeparateSectionCardState extends State<SeparateSectionCard> {
  SeparateWealth? _wealth;

  @override
  void initState() {
    super.initState();
    _load();
    dataRevision.addListener(_load);
  }

  @override
  void dispose() {
    dataRevision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final loans = await LoanStore.load();
      final cards = await CardStore.load();
      if (mounted) setState(() => _wealth = buildSeparateWealth(loans: loans, cards: cards));
    } catch (_) {
      // A damaged saved record must not make the whole section disappear; its tiles show dashes instead.
      if (mounted) setState(() => _wealth = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final w = _wealth;
    // The title and tiles always show. Before the data loads, or if it cannot be read, the values are dashes.
    final loanValue = w == null ? '—' : money(w.loanOutstandingCents / 100);
    final loanCount = w == null ? '—' : '${w.loanCount}';
    final cardCount = w == null ? '—' : '${w.cardCount}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('home_shown_sep'), style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 15)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: MonovaStatTile(
                label: tr('home_loans_to_repay'),
                value: loanValue,
                color: c.expense,
                wrapLabel: true,
                onTap: () => context.push('/loans'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MonovaStatTile(
                label: tr('home_loans_open'),
                value: loanCount,
                wrapLabel: true,
                onTap: () => context.push('/loans'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MonovaStatTile(
                label: tr('home_cards_saved'),
                value: cardCount,
                wrapLabel: true,
                onTap: () => context.push('/cards'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          tr('home_not_counted'),
          style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }
}
