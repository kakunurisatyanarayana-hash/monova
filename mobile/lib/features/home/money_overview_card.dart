import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';

import 'package:go_router/go_router.dart';

import '../../core/data_revision.dart';

import '../../core/bill_store.dart';
import '../../core/card_store.dart';
import '../../core/credit_ledger.dart';
import '../../core/format.dart';
import '../../core/groups_store.dart';
import '../../core/theme.dart';
import '../../core/vault_store.dart';
import '../../core/widgets.dart';

/// Everything the app is tracking, read from this device: what customers owe, what groups and split bills
/// still need to settle, and how many cards and notes are saved. Each tile opens its page.
class MoneyOverviewCard extends StatefulWidget {
  const MoneyOverviewCard({super.key});

  @override
  State<MoneyOverviewCard> createState() => _MoneyOverviewCardState();
}

class _MoneyOverviewCardState extends State<MoneyOverviewCard> {
  _Totals? _totals;
  Object? _error;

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
      final today = dateOnly(DateTime.now());
      final accounts = await CreditLedgerStore.load();
      var creditDue = 0;
      for (final a in accounts) {
        creditDue += computeStatement(a, today).totalCents;
      }

      final groups = await GroupStore.load();
      var groupsToSettle = 0;
      var groupPayments = 0;
      for (final g in groups) {
        for (final p in g.settlements) {
          groupsToSettle += p.cents;
          groupPayments++;
        }
      }

      final bills = await BillStore.load();
      var billsToSettle = 0;
      var billPayments = 0;
      for (final b in bills) {
        for (final s in b.settlements) {
          billsToSettle += s.cents;
          billPayments++;
        }
      }

      final cards = await CardStore.load();
      final notes = await VaultStore.load();

      if (mounted) {
        setState(
          () => _totals = _Totals(
            creditDue: creditDue,
            creditCustomers: accounts.length,
            groupsToSettle: groupsToSettle,
            groupPayments: groupPayments,
            billsToSettle: billsToSettle,
            billPayments: billPayments,
            billsSaved: bills.length,
            cards: cards.length,
            notes: notes.length,
          ),
        );
      }
    } catch (e) {
      debugPrint('Money overview failed: $e');
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final t = _totals;
    return MonovaCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr('home_mo_title'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            tr('home_mo_sub'),
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
          const SizedBox(height: 14),
          if (_error != null)
            Text(tr('home_mo_error'), style: TextStyle(color: c.expense))
          else if (t == null)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            LayoutBuilder(
              builder: (context, bounds) {
                final single =
                    bounds.maxWidth <
                    MediaQuery.textScalerOf(context).scale(300);
                final width = single
                    ? bounds.maxWidth
                    : (bounds.maxWidth - 10) / 2;
                final tiles = [
                  _Tile(
                    label: tr('home_customers_owe'),
                    value: money(t.creditDue / 100),
                    note: t.creditCustomers == 1
                        ? tr('home_one_customer')
                        : trf('home_n_customers', {'n': t.creditCustomers}),
                    color: t.creditDue > 0 ? c.expense : c.income,
                    onTap: () => context.push('/ledger'),
                  ),
                  _Tile(
                    label: tr('home_group_open'),
                    value: money(t.groupsToSettle / 100),
                    note: t.groupPayments == 1
                        ? tr('home_one_payment')
                        : trf('home_n_payments', {'n': t.groupPayments}),
                    color: t.groupsToSettle > 0 ? c.warning : c.income,
                    onTap: () => context.push('/groups'),
                  ),
                  _Tile(
                    label: tr('home_split_open'),
                    value: money(t.billsToSettle / 100),
                    note: trf('home_bills_note', {
                      'saved': t.billsSaved,
                      'payments': t.billPayments == 1
                          ? tr('home_one_payment')
                          : trf('home_n_payments', {'n': t.billPayments}),
                    }),
                    color: t.billsToSettle > 0 ? c.warning : c.income,
                    onTap: () => context.push('/tools/split'),
                  ),
                  _Tile(
                    label: tr('home_cards_notes'),
                    value: '${t.cards} · ${t.notes}',
                    note: tr('home_cards_notes_saved'),
                    color: c.accentStart,
                    onTap: () => context.push('/saved-cards'),
                  ),
                ];
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final tile in tiles)
                      SizedBox(width: width, child: tile),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _Totals {
  const _Totals({
    required this.creditDue,
    required this.creditCustomers,
    required this.groupsToSettle,
    required this.groupPayments,
    required this.billsToSettle,
    required this.billPayments,
    required this.billsSaved,
    required this.cards,
    required this.notes,
  });

  final int creditDue;
  final int creditCustomers;
  final int groupsToSettle;
  final int groupPayments;
  final int billsToSettle;
  final int billPayments;
  final int billsSaved;
  final int cards;
  final int notes;
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.value,
    required this.note,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String value;
  final String note;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Text(
              label,
              style: TextStyle(
                color: c.muted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(note, style: TextStyle(color: c.muted, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
