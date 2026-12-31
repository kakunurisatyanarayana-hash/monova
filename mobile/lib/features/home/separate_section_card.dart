import 'package:material_ui/material_ui.dart';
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
  int? _cards;
  int _revision = 0;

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
    final revision = ++_revision;
    await Future.wait([_loadLoans(revision), _loadCards(revision)]);
  }

  Future<void> _loadLoans(int revision) async {
    SeparateWealth? result;
    try {
      result = buildSeparateWealth(
        loans: await LoanStore.load(),
        cards: const [],
      );
    } catch (error) {
      debugPrint('Loan totals unavailable (${error.runtimeType})');
    }
    if (mounted && revision == _revision) setState(() => _wealth = result);
  }

  Future<void> _loadCards(int revision) async {
    int? count;
    try {
      count = (await CardStore.load()).length;
    } catch (error) {
      debugPrint('Card count unavailable (${error.runtimeType})');
    }
    if (mounted && revision == _revision) setState(() => _cards = count);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final w = _wealth;
    // The title and tiles always show. Before the data loads, or if it cannot be read, the values are dashes.
    final loanValue = w == null ? '—' : money(w.loanOutstandingCents / 100);
    final loanCount = w == null ? '—' : '${w.loanCount}';
    final cardCount = _cards?.toString() ?? '—';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('home_liabilities'),
          style: TextStyle(
            color: c.ink,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, bounds) {
            final width = bounds.maxWidth;
            final minimum = MediaQuery.textScalerOf(context).scale(124);
            final columns = width >= 3 * minimum + 16
                ? 3
                : width >= 2 * minimum + 8
                ? 2
                : 1;
            final tileWidth = (width - 8 * (columns - 1)) / columns;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: columns == 2 ? width : tileWidth,
                  child: MonovaStatTile(
                    label: tr('home_loans_to_repay'),
                    value: loanValue,
                    color: c.expense,
                    onTap: () => context.push('/loans'),
                  ),
                ),
                SizedBox(
                  width: tileWidth,
                  child: MonovaStatTile(
                    label: tr('home_loans_open'),
                    value: loanCount,
                    onTap: () => context.push('/loans'),
                  ),
                ),
                SizedBox(
                  width: tileWidth,
                  child: MonovaStatTile(
                    label: tr('home_cards_saved'),
                    value: cardCount,
                    onTap: () => context.push('/saved-cards'),
                  ),
                ),
              ],
            );
          },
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
