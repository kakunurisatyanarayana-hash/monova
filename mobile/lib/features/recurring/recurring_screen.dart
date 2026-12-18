import 'package:monova_app/core/input_rules.dart';
import 'package:flutter/material.dart';

import '../../shared/calendar_nav.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/providers.dart';

final recurringProvider = FutureProvider.autoDispose<List<RecurringItem>>((ref) => ref.watch(repositoryProvider).recurring());

/// Repeating entries such as rent, subscriptions or salary. Turn them on or off, add new ones, or create the due entries now.
class RecurringScreen extends ConsumerWidget {
  const RecurringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(recurringProvider);
    final c = context.monova;
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(tr('nav_recurring')),
        actions: [
          IconButton(
            tooltip: tr('ledger_recurring_run_due'),
            onPressed: () async {
              final count = await ref.read(repositoryProvider).runDueRecurring();
              ref.invalidate(recurringProvider);
              ref.invalidate(dashboardProvider);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(count == 0 ? tr('ledger_recurring_nothing_due') : trf('ledger_recurring_created', {'count': count})),
                ));
              }
            },
            icon: Icon(Icons.playlist_play_rounded, color: c.accentStart),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: c.accentStart,
        foregroundColor: c.onAccent,
        onPressed: () => FormSheet.show<void>(context, title: tr('ledger_recurring_new_title'), child: const _RecurringForm()),
        icon: const Icon(Icons.repeat_rounded),
        label: Text(tr('nav_add')),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(recurringProvider.future),
        child: items.when(
          loading: () => const LoadingBox(),
          error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(recurringProvider)),
          data: (list) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              if (list.isEmpty)
                EmptyState(
                  icon: Icons.repeat_rounded,
                  title: tr('ledger_recurring_empty_title'),
                  message: tr('ledger_recurring_empty_msg'),
                ),
              for (final r in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: MonovaCard(
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: c.border,
                          child: Icon(r.type == 'Income' ? Icons.south_west_rounded : Icons.north_east_rounded,
                              color: r.type == 'Income' ? c.income : c.warning, size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(
                                trf('ledger_recurring_next', {'freq': r.frequency == 'Weekly' ? tr('ledger_freq_weekly') : tr('ledger_freq_monthly'), 'date': dayLabel(r.nextRunOn)}),
                                style: TextStyle(color: c.muted, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        AmountText(money(r.amount), size: 14),
                        Switch(
                          value: r.isActive,
                          onChanged: (v) async {
                            await ref.read(repositoryProvider).setRecurringActive(r.id, active: v);
                            ref.invalidate(recurringProvider);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecurringForm extends ConsumerStatefulWidget {
  const _RecurringForm();

  @override
  ConsumerState<_RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends ConsumerState<_RecurringForm> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _amount = TextEditingController();
  String _type = 'Expense';
  String _frequency = 'Monthly';
  String? _accountId;
  DateTime _startOn = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false) || _accountId == null) return;
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      await ref.read(repositoryProvider).addRecurring(
            type: _type,
            amount: parseAmount(_amount.text)!,
            title: _title.text.trim(),
            frequency: _frequency,
            startOn: _startOn,
            accountId: _accountId!,
          );
      ref.invalidate(recurringProvider);
    }, success: tr('ledger_recurring_added'));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<String>(
            segments: [ButtonSegment(value: 'Expense', label: Text(tr('add_expense'))), ButtonSegment(value: 'Income', label: Text(tr('add_income')))],
            selected: {_type},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _title,
            decoration: InputDecoration(label: MonovaFieldLabel(tr('ledger_recurring_name_label'))),
            validator: (v) => (v == null || v.trim().isEmpty) ? tr('ledger_recurring_name_req') : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters,
            decoration: InputDecoration(labelText: tr('ledger_amount'), prefixText: '₹ '),
            validator: validateAmount,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            isExpanded: true,
            isDense: false,
            itemHeight: null,
            initialValue: _frequency,
            decoration: InputDecoration(label: MonovaFieldLabel(tr('ledger_recurring_how_often'))),
            items: [
              DropdownMenuItem(value: 'Monthly', child: Text(tr('ledger_freq_monthly'))),
              DropdownMenuItem(value: 'Weekly', child: Text(tr('ledger_freq_weekly'))),
            ],
            onChanged: (v) => setState(() => _frequency = v ?? 'Monthly'),
          ),
          const SizedBox(height: 12),
          accounts.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, __) => Text(tr('ledger_recurring_accounts_err')),
            data: (list) => DropdownButtonFormField<String>(
              isExpanded: true,
              isDense: false,
              itemHeight: null,
              initialValue: _accountId,
              decoration: InputDecoration(label: MonovaFieldLabel(_type == 'Income' ? tr('ledger_received_into') : tr('ledger_paid_from'))),
              menuMaxHeight: 260,
              items: [for (final a in list.where((a) => a.isActive)) DropdownMenuItem(value: a.id, child: Text(a.name))],
              onChanged: (v) => setState(() => _accountId = v),
              validator: (v) => v == null ? tr('ledger_choose_account') : null,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await pickDate(
                context: context,
                initialDate: _startOn,
                firstDate: DateTime(2000),
                lastDate: DateTime.now().add(const Duration(days: 366)),
              );
              if (picked != null) setState(() => _startOn = picked);
            },
            icon: const Icon(Icons.calendar_today_rounded, size: 18),
            label: Text(trf('ledger_recurring_starts', {'date': dayLabel(_startOn)})),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _saving ? null : _save, child: Text(tr('common_save'))),
        ],
      ),
    );
  }
}
