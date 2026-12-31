import '../desk/live_host.dart';
import 'package:go_router/go_router.dart';
import '../../shared/product_scan.dart';
import 'package:monova_app/core/input_rules.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/attachments.dart';
import '../../core/entry_store.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/reminders.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../shared/date_inputs.dart';
import '../documents/attachments_panel.dart';

String _id() => DateTime.now().microsecondsSinceEpoch.toString();

String _dmy(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Purchases with warranty and return deadlines, receipts, and a link to Monova Finance.
class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  List<Purchase> _items = [];
  bool _loaded = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await inModule(context, EntryStore.loadPurchases);
      if (mounted) {
        setState(() {
        _items = list;
        _loaded = true;
      });
      }
    } catch (e) {
      debugPrint('Purchases load failed: $e');
      if (mounted) {
        setState(() {
        _error = e;
        _loaded = true;
      });
      }
    }
  }

  /// Saves the purchases and keeps Monova Finance and the warranty reminders in step with them.
  Future<void> _save(List<Purchase> updated, {Purchase? removed}) async {
    setState(() => _items = updated);
    try {
      final live = isLive(context);
      await inModule(context, () => EntryStore.savePurchases(updated), write: true);
      if (live) return;
      final entries = await EntryStore.loadEntries();
      final recorded = {for (final p in updated) if (p.recordSpend) p.id};
      await EntryStore.saveEntries(mergePurchaseEntries(entries, updated, recorded));

      var reminders = await ReminderStore.load();
      for (final p in updated) {
        reminders = syncWarrantyReminder(reminders, p, enabled: p.remindWarranty);
      }
      if (removed != null) {
        reminders = syncWarrantyReminder(reminders, removed, enabled: false);
      }
      await ReminderStore.save(reminders);

      if (removed != null) {
        final all = await AttachmentStore.load();
        await AttachmentStore.save([for (final a in all) if (a.ownerId != removed.id) a]);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('ledger_purchases_save_err'))));
        await _load();
      }
    }
  }

  Future<void> _add() async {
    final result = await FormSheet.show<Purchase>(context, title: tr('ledger_purchases_add_title'), child: const _PurchaseForm());
    if (result == null) return;
    await _save([result, ..._items]);
  }

  Future<void> _edit(Purchase p) async {
    final result = await FormSheet.show<Purchase>(context, title: tr('ledger_purchases_edit_title'), child: _PurchaseForm(initial: p));
    if (result == null) return;
    await _save([for (final x in _items) x.id == p.id ? result : x]);
  }

  Future<void> _delete(Purchase p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('ledger_purchases_delete_q')),
        content: Text(trf('ledger_purchases_delete_body', {'name': p.name})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.monova.expense),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('common_delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _save(_items.where((x) => x.id != p.id).toList(), removed: p);
  }

  void _receipts(Purchase p) {
    FormSheet.show<void>(
      context,
      title: trf('ledger_purchases_receipts_title', {'name': p.name}),
      child: AttachmentsPanel(ownerId: p.id, kind: 'receipt', emptyText: tr('ledger_purchases_no_receipt')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final today = DateTime.now();
    final open = openWarranties(_items, today);
    return Scaffold(
      appBar: AppBar(
        actions: [IconButton(tooltip: tr('desk_title'), icon: const Icon(Icons.point_of_sale_outlined), onPressed: () => context.push('/register?desk=stock'))],
        title: MonovaPageTitle(tr('ledger_purchases_title')),
      ),
      bottomNavigationBar: _loaded && _items.isNotEmpty && _error == null
          ? PageActionBar(onPressed: _add, icon: const Icon(Icons.add_rounded), label: Text(tr('nav_add')))
          : null,
      body: !_loaded
          ? const LoadingBox()
          : _error != null
              ? EmptyState(icon: Icons.error_outline_rounded, title: tr('ledger_purchases_open_err'), message: tr('ledger_purchases_open_msg'))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    if (_items.isNotEmpty) ...[
                      MonovaCard(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Icon(Icons.verified_user_outlined, color: c.accentStart),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                open.isEmpty
                                    ? tr('ledger_purchases_none_running')
                                    : open.length == 1
                                        ? trf('ledger_purchases_running_one', {'date': _dmy(open.first.warrantyUntil!)})
                                        : trf('ledger_purchases_running_many', {'count': open.length, 'date': _dmy(open.first.warrantyUntil!)}),
                                style: TextStyle(color: c.ink, height: 1.4),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_items.isEmpty)
                      EmptyState(
                        icon: Icons.receipt_long_rounded,
                        title: tr('ledger_purchases_empty_title'),
                        message: tr('ledger_purchases_empty_msg'),
                        actionLabel: tr('ledger_purchases_add_first'),
                        onAction: _add,
                      )
                    else
                      for (final p in _items) ...[
                        _PurchaseTile(
                          purchase: p,
                          today: today,
                          onEdit: () => _edit(p),
                          onDelete: () => _delete(p),
                          onReceipts: () => _receipts(p),
                        ),
                        const SizedBox(height: 10),
                      ],
                  ],
                ),
    );
  }
}

class _PurchaseTile extends StatelessWidget {
  const _PurchaseTile({required this.purchase, required this.today, required this.onEdit, required this.onDelete, required this.onReceipts});

  final Purchase purchase;
  final DateTime today;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onReceipts;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final day = DateTime(today.year, today.month, today.day);
    final until = purchase.warrantyUntil;
    final left = until?.difference(day).inDays;
    final returnBy = purchase.returnBy;
    final returnOpen = returnBy != null && !returnBy.isBefore(day);
    return MonovaCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      onTap: onEdit,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(purchase.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  '${purchase.retailer.isEmpty ? tr('ledger_purchases_no_shop') : purchase.retailer} · ${_dmy(purchase.date)} · ${money(purchase.cents / 100)}',
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (until != null)
                      _Chip(
                        text: left! >= 0 ? trf('ledger_purchases_days_left', {'days': left}) : trf('ledger_purchases_ended', {'date': _dmy(until)}),
                        color: left >= 0 ? c.income : c.muted,
                      ),
                    if (returnOpen) _Chip(text: trf('ledger_purchases_return_by', {'date': _dmy(returnBy)}), color: c.warning),
                    if (purchase.recordSpend) _Chip(text: tr('ledger_purchases_in_finance'), color: c.accentStart),
                    if (purchase.remindWarranty && until != null && left! >= 0) _Chip(text: tr('ledger_purchases_reminder_set'), color: c.accentEnd),
                  ],
                ),
              ],
            ),
          ),
          IconButton(tooltip: tr('ledger_purchases_receipts_tip'), icon: Icon(Icons.receipt_outlined, color: c.accentStart), onPressed: onReceipts),
          IconButton(tooltip: tr('common_delete'), icon: Icon(Icons.delete_outline_rounded, color: c.muted), onPressed: onDelete),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99)),
      child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}

class _PurchaseForm extends StatefulWidget {
  const _PurchaseForm({this.initial});

  final Purchase? initial;

  @override
  State<_PurchaseForm> createState() => _PurchaseFormState();
}

class _PurchaseFormState extends State<_PurchaseForm> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _retailer = TextEditingController(text: widget.initial?.retailer ?? '');
  late final _amount = TextEditingController(
    text: widget.initial == null ? '' : (widget.initial!.cents / 100).toStringAsFixed(2),
  );
  late final _warranty = TextEditingController(text: '${widget.initial?.warrantyMonths ?? 12}');
  late final _returnDays = TextEditingController(text: '${widget.initial?.returnDays ?? 0}');
  late DateTime _date = widget.initial?.date ?? DateTime.now();
  late bool _recordSpend = widget.initial?.recordSpend ?? true;
  late bool _remind = widget.initial?.remindWarranty ?? true;
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _retailer.dispose();
    _amount.dispose();
    _warranty.dispose();
    _returnDays.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final amount = double.tryParse(_amount.text.replaceAll(',', '').trim());
    final warranty = int.tryParse(_warranty.text.trim()) ?? -1;
    final ret = int.tryParse(_returnDays.text.trim()) ?? -1;
    if (name.isEmpty) {
      setState(() => _error = tr('ledger_purchases_name_req'));
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _error = tr('ledger_purchases_amount_req'));
      return;
    }
    if (warranty < 0 || warranty > 120 || ret < 0 || ret > 365) {
      setState(() => _error = tr('ledger_purchases_range_err'));
      return;
    }
    Navigator.of(context).pop(Purchase(
      id: widget.initial?.id ?? _id(),
      name: name,
      retailer: _retailer.text.trim(),
      cents: (amount * 100).round(),
      date: DateTime(_date.year, _date.month, _date.day),
      warrantyMonths: warranty,
      returnDays: ret,
      recordSpend: _recordSpend,
      remindWarranty: _remind,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), controller: _name, autofocus: widget.initial == null, textInputAction: TextInputAction.next, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: tr('ledger_purchases_item'), suffixIcon: ProductScanButton(controller: _name))),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _retailer, textInputAction: TextInputAction.next, textCapitalization: TextCapitalization.words, decoration: InputDecoration(label: MonovaFieldLabel(tr('ledger_purchases_shop')))),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _amount, textInputAction: TextInputAction.next, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: amountFormatters, decoration: InputDecoration(labelText: tr('ledger_purchases_amount_paid'), prefixText: '₹ ')),
        const SizedBox(height: 12),
        DateSelector(label: tr('ledger_purchases_date'), value: _date, firstYear: 2000, onChanged: (d) => setState(() => _date = d)),
        const SizedBox(height: 12),
        MonovaFieldPair(
          first: TextField(onChanged: (_) => _clearError(), controller: _warranty, textInputAction: TextInputAction.next, keyboardType: TextInputType.number, inputFormatters: wholeNumberFormatters, decoration: InputDecoration(label: MonovaFieldLabel(tr('ledger_purchases_warranty')), helperText: tr('ledger_zero_none'))),
          second: TextField(onChanged: (_) => _clearError(), controller: _returnDays, textInputAction: TextInputAction.done, keyboardType: TextInputType.number, inputFormatters: wholeNumberFormatters, decoration: InputDecoration(label: MonovaFieldLabel(tr('ledger_purchases_return_within')), helperText: tr('ledger_zero_none'))),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('ledger_purchases_record_spend')),
          subtitle: Text(tr('ledger_purchases_record_spend_sub')),
          value: _recordSpend,
          onChanged: (v) => setState(() => _recordSpend = v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('ledger_purchases_remind')),
          subtitle: Text(tr('ledger_purchases_remind_sub')),
          value: _remind,
          onChanged: (v) => setState(() => _remind = v),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(widget.initial == null ? tr('ledger_save_new_purchase') : tr('ledger_save_changes'))),
      ],
    );
  }
}
