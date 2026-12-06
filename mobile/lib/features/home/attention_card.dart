import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/attention.dart';
import '../../core/auto_alerts.dart';
import '../../core/complaint_store.dart';
import '../../core/entry_store.dart';
import '../../core/rent_status.dart';
import '../../core/i18n.dart';
import '../../core/money_plans.dart';
import '../../core/sip.dart';
import '../../core/format.dart';
import '../../core/notify.dart';
import '../../core/reminders.dart';
import '../../core/property_store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// The first thing on Home: what needs attention today. It hides itself into one calm line when nothing is due.
class AttentionCard extends StatefulWidget {
  const AttentionCard({super.key});

  @override
  State<AttentionCard> createState() => _AttentionCardState();
}

class _AttentionCardState extends State<AttentionCard> {
  List<AttentionItem> _items = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final purchases = await EntryStore.loadPurchases();
      final (book, _) = await PropertyStore.loadWithRetention(DateTime.now());
      final now = DateTime.now();
      await PlansStore.runRecurring(now);
      final reminders = await ReminderStore.load();
      // Keep phone alerts in step with the saved reminders and the rent and loan dates each time Home opens.
      if (reminderAlertsSupported) {
        for (final r in reminders) {
          await scheduleReminderAlert(r);
        }
        await syncAutoAlerts(now: now);
      }
      final complaints = await ComplaintStore.loadComplaints();
      final items = [
        ...complaintAttentionItems(complaints, book),
        ...rentSummaryItems(book, now),
        ...attentionItems(purchases: purchases, book: book, today: now),
        ...reminderAttentionItems(reminders, now),
        ...sipAttention(await SipStore.load(), now),
      ];
      if (mounted)
        setState(() {
          _items = items;
          _loaded = true;
        });
    } catch (_) {
      // A damaged record must not break the Home page; the card just shows nothing to do.
      if (mounted) setState(() => _loaded = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    if (!_loaded) return const SizedBox.shrink();
    if (_items.isEmpty) {
      return MonovaCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.check_circle_outline_rounded, color: c.income),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tr('attention_none'),
                style: TextStyle(color: c.muted),
              ),
            ),
          ],
        ),
      );
    }
    final shown = _items.take(4).toList();
    return MonovaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('attention_title'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (_items.length > shown.length)
                Text(
                  trf('home_n_more', {'n': _items.length - shown.length}),
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final item in shown)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                await context.push(item.route);
                if (mounted) _load();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: item.urgent ? c.expense : c.warning,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            item.detail,
                            style: TextStyle(color: c.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: c.muted),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// SIPs that are due today and unpaid, or with earlier months unpaid.
List<AttentionItem> sipAttention(List<SipPlan> plans, DateTime now) {
  return [
    for (final p in plans)
      if (pendingCents(p, now) > 0)
        AttentionItem(
          title: sipStateFor(p, now) == SipState.pending
              ? trf('home_sip_due_today', {'name': p.name})
              : trf('home_sip_unpaid', {'name': p.name}),
          detail: trf('home_unpaid_tap', {'amount': money(pendingCents(p, now) / 100)}),
          route: '/sip',
          urgent: sipStateFor(p, now) == SipState.pending,
        ),
  ];
}
