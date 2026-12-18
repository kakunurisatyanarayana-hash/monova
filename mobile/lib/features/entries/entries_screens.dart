import 'package:monova_app/core/input_rules.dart';
import 'package:flutter/material.dart';

import 'package:go_router/go_router.dart';

import '../../core/ui/monova_components.dart';

import 'package:flutter/services.dart';

import '../../core/entry_store.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../shared/date_inputs.dart';

// Names here are also used by the voice parser and by saved entries, so keep existing names unchanged.
const incomeCategories = [
  'Salary',
  'Business income',
  'Freelance income',
  'Commission',
  'Bonus',
  'Rental income',
  'Agricultural income',
  'Interest received',
  'Dividends',
  'Pension',
  'Gift received',
  'Refund',
  'Reimbursement',
  'Other income',
];
const spendingCategories = [
  'Food',
  'Groceries',
  'Dining out',
  'Snacks and tea',
  'Shopping',
  'Clothing',
  'Transport',
  'Fuel',
  'Vehicle service',
  'Travel',
  'Healthcare',
  'Medicines',
  'Insurance',
  'Education',
  'Childcare',
  'Utilities',
  'Electricity',
  'Water',
  'Gas',
  'Mobile and internet',
  'Housing',
  'Rent',
  'Home repairs',
  'Household help',
  'Entertainment',
  'Subscriptions',
  'Personal care',
  'Gifts and donations',
  'Festivals and puja',
  'Loan EMI',
  'Taxes',
  'Bank charges',
  'Farming',
  'Business',
  'Pets',
  'Other',
];

// Display-only translation keys for the stored category names above.
const _catKeys = <String, String>{
  'Salary': 'ledger_cat_salary',
  'Business income': 'ledger_cat_business_income',
  'Freelance income': 'ledger_cat_freelance_income',
  'Commission': 'ledger_cat_commission',
  'Bonus': 'ledger_cat_bonus',
  'Rental income': 'ledger_cat_rental_income',
  'Agricultural income': 'ledger_cat_agri_income',
  'Interest received': 'ledger_cat_interest',
  'Dividends': 'ledger_cat_dividends',
  'Pension': 'ledger_cat_pension',
  'Gift received': 'ledger_cat_gift_received',
  'Refund': 'ledger_cat_refund',
  'Reimbursement': 'ledger_cat_reimbursement',
  'Other income': 'ledger_cat_other_income',
  'Food': 'ledger_cat_food',
  'Groceries': 'ledger_cat_groceries',
  'Dining out': 'ledger_cat_dining',
  'Snacks and tea': 'ledger_cat_snacks',
  'Shopping': 'ledger_cat_shopping',
  'Clothing': 'ledger_cat_clothing',
  'Transport': 'ledger_cat_transport',
  'Fuel': 'ledger_cat_fuel',
  'Vehicle service': 'ledger_cat_vehicle_service',
  'Travel': 'ledger_cat_travel',
  'Healthcare': 'ledger_cat_healthcare',
  'Medicines': 'ledger_cat_medicines',
  'Insurance': 'ledger_cat_insurance',
  'Education': 'ledger_cat_education',
  'Childcare': 'ledger_cat_childcare',
  'Utilities': 'ledger_cat_utilities',
  'Electricity': 'ledger_cat_electricity',
  'Water': 'ledger_cat_water',
  'Gas': 'ledger_cat_gas',
  'Mobile and internet': 'ledger_cat_mobile_internet',
  'Housing': 'ledger_cat_housing',
  'Rent': 'ledger_cat_rent',
  'Home repairs': 'ledger_cat_home_repairs',
  'Household help': 'ledger_cat_household_help',
  'Entertainment': 'ledger_cat_entertainment',
  'Subscriptions': 'ledger_cat_subscriptions',
  'Personal care': 'ledger_cat_personal_care',
  'Gifts and donations': 'ledger_cat_gifts_donations',
  'Festivals and puja': 'ledger_cat_festivals',
  'Loan EMI': 'ledger_cat_loan_emi',
  'Taxes': 'ledger_cat_taxes',
  'Bank charges': 'ledger_cat_bank_charges',
  'Farming': 'ledger_cat_farming',
  'Business': 'ledger_cat_business',
  'Pets': 'ledger_cat_pets',
  'Other': 'ledger_cat_other',
};

String _cat(String name) {
  final key = _catKeys[name];
  return key == null ? name : tr(key);
}

String _id() => DateTime.now().microsecondsSinceEpoch.toString();

String _dmy(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

Future<void> showLocalMoneyEntry(
  BuildContext context, {
  required bool income,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final entry = await FormSheet.show<MoneyEntry>(
    context,
    title: income ? tr('ledger_ent_record_income') : tr('ledger_ent_record_spend'),
    child: _EntryForm(income: income),
  );
  if (entry == null) return;
  try {
    final entries = await EntryStore.loadEntries();
    await EntryStore.saveEntries([...entries, entry]);
    if (messenger.mounted)
      messenger.showSnackBar(SnackBar(content: Text(tr('ledger_ent_saved'))));
  } catch (_) {
    if (messenger.mounted)
      messenger.showSnackBar(
        SnackBar(
          content: Text(tr('ledger_ent_save_err')),
        ),
      );
  }
}

/// Income and spending: a monthly summary, spending by category, every entry, and CSV export.
class EntriesScreen extends StatefulWidget {
  const EntriesScreen({super.key});

  @override
  State<EntriesScreen> createState() => _EntriesScreenState();
}

class _EntriesScreenState extends State<EntriesScreen> {
  List<MoneyEntry> _entries = [];
  bool _loaded = false;
  Object? _error;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await EntryStore.loadEntries();
      if (mounted)
        setState(() {
          _entries = list;
          _loaded = true;
        });
    } catch (e) {
      debugPrint('Entries load failed: $e');
      if (mounted)
        setState(() {
          _error = e;
          _loaded = true;
        });
    }
  }

  Future<void> _save(List<MoneyEntry> updated) async {
    setState(() => _entries = updated);
    try {
      await EntryStore.saveEntries(updated);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('ledger_ent_save_fail')),
          ),
        );
    }
  }

  Future<void> _add({MoneyEntry? existing}) async {
    if (existing != null && existing.id.startsWith('prop-')) {
      _fromPropertyNotice();
      return;
    }
    final result = await FormSheet.show<MoneyEntry>(
      context,
      title: existing == null ? tr('ledger_ent_add_title') : tr('ledger_ent_edit_title'),
      child: _EntryForm(initial: existing),
    );
    if (result == null) return;
    final updated = [
      for (final e in _entries)
        if (e.id != result.id) e,
      result,
    ]..sort((a, b) => b.date.compareTo(a.date));
    await _save(updated);
  }

  void _fromPropertyNotice() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tr('ledger_ent_property'),
        ),
      ),
    );
  }

  Future<void> _delete(MoneyEntry e) async {
    if (e.id.startsWith('prop-')) {
      _fromPropertyNotice();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('ledger_ent_del_title')),
        content: Text(trf('ledger_ent_del_msg', {
          'title': e.title,
          'amount': money(e.cents / 100),
        })),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('common_cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.monova.expense,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('common_delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _save(_entries.where((x) => x.id != e.id).toList());
  }

  Future<void> _copyCsv() async {
    await Clipboard.setData(ClipboardData(text: entriesToCsv(_entries)));
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('ledger_ent_csv_copied')),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final now = DateTime.now();
    final month = monthSummary(_entries, now.year, now.month);
    final categories = spendingByCategory(_entries, now.year, now.month);
    final shown = _entries
        .where(
          (e) =>
              _filter == 'all' || (_filter == 'income' ? e.isIncomeEntry : !e.income),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(tr('ledger_ent_title')),
        actions: [
          IconButton(
            tooltip: tr('ledger_ent_monthly_review'),
            icon: const Icon(Icons.bar_chart_rounded),
            onPressed: () => context.push('/monthly-review'),
          ),
          IconButton(
            tooltip: tr('ledger_ent_copy_csv_tip'),
            icon: const Icon(Icons.table_chart_outlined),
            onPressed: _entries.isEmpty ? null : _copyCsv,
          ),
        ],
      ),
      body: !_loaded
          ? const LoadingBox()
          : _error != null
          ? EmptyState(
              icon: Icons.error_outline_rounded,
              title: tr('ledger_ent_open_err'),
              message: tr('ledger_ent_open_err_msg'),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                MonovaHeroFigure(
                  label: tr('ledger_ent_saved_month'),
                  value: money(month.savings / 100),
                  color: month.savings >= 0 ? c.accentStart : c.expense,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: MonovaStatTile(
                        label: tr('ledger_ent_income'),
                        value: money(month.income / 100),
                        color: c.income,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MonovaStatTile(
                        label: tr('ledger_ent_spent'),
                        value: money(month.spent / 100),
                        color: c.expense,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MonovaStatTile(
                        label: tr('ledger_ent_entries'),
                        value: '${_entries.length}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                MonovaActionRow(
                  primary: MonovaAction(
                    label: tr('ledger_ent_add'),
                    onPressed: () => _add(),
                  ),
                  secondary: [
                    MonovaAction(
                      label: tr('ledger_ent_copy_csv'),
                      onPressed: _entries.isEmpty ? null : _copyCsv,
                      icon: Icons.table_chart_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (categories.isNotEmpty)
                  MonovaCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (categories.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(
                            tr('ledger_ent_where'),
                            style: TextStyle(
                              color: c.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final cat in categories.take(5))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(child: Text(_cat(cat.key))),
                                      Text(
                                        money(cat.value / 100),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  ProgressBar(
                                    value: month.spent == 0
                                        ? 0
                                        : cat.value * 100 / month.spent,
                                    color: c.expense,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                MonovaSegmentedTabs<String>(
                  segments: [
                    ('all', tr('ledger_ent_all')),
                    ('income', tr('ledger_ent_income')),
                    ('spent', tr('ledger_ent_spending')),
                  ],
                  selected: _filter,
                  onChanged: (v) => setState(() => _filter = v),
                ),
                const SizedBox(height: 12),
                if (_entries.isEmpty)
                  EmptyState(
                    icon: Icons.swap_vert_rounded,
                    title: tr('ledger_ent_none'),
                    message: tr('ledger_ent_none_msg'),
                    actionLabel: tr('ledger_ent_add_first'),
                    onAction: () => _add(),
                  )
                else if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        tr('ledger_ent_nothing'),
                        style: TextStyle(color: c.muted),
                      ),
                    ),
                  )
                else
                  MonovaRecordGroup(
                    children: [
                      for (final e in shown)
                        MonovaRecordRow(
                          letter: e.title.isEmpty ? '?' : e.title[0],
                          title: e.title,
                          subtitle: '${_cat(e.category)} · ${_dmy(e.date)}',
                          amount:
                              '${e.income ? '+' : '-'} ${money(e.cents / 100)}',
                          amountColor: e.income ? c.income : c.expense,
                          onTap: () => _add(existing: e),
                          trailing: IconButton(
                            tooltip: tr('common_delete'),
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: c.muted,
                              size: 20,
                            ),
                            onPressed: () => _delete(e),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: c.muted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _EntryForm extends StatefulWidget {
  const _EntryForm({this.initial, this.income = false});

  final MoneyEntry? initial;
  final bool income;

  @override
  State<_EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<_EntryForm> {
  late bool _income = widget.initial?.income ?? widget.income;
  late DateTime _date = widget.initial?.date ?? DateTime.now();
  late final _title = TextEditingController(text: widget.initial?.title ?? '');
  late final _amount = TextEditingController(
    text: widget.initial == null
        ? ''
        : (widget.initial!.cents / 100).toStringAsFixed(2),
  );
  late final _notes = TextEditingController(text: widget.initial?.notes ?? '');
  late String _category =
      widget.initial?.category ??
      (_income ? incomeCategories.first : spendingCategories.first);
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _setType(bool income) {
    setState(() {
      _income = income;
      final list = income ? incomeCategories : spendingCategories;
      if (!list.contains(_category)) _category = list.first;
    });
  }

  void _save() {
    final title = _title.text.trim();
    final amount = double.tryParse(_amount.text.replaceAll(',', '').trim());
    if (amount == null || !amount.isFinite || amount < 0.01) {
      setState(() => _error = tr('ledger_ent_err_amount'));
      return;
    }
    Navigator.of(context).pop(
      MoneyEntry(
        id: widget.initial?.id ?? _id(),
        income: _income,
        title: title.isEmpty ? _category : title,
        category: _category,
        cents: (amount * 100).round(),
        date: DateTime(_date.year, _date.month, _date.day),
        notes: _notes.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final categories = _income ? incomeCategories : spendingCategories;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(
              value: false,
              label: Text(tr('ledger_ent_spent')),
              icon: const Icon(Icons.north_east_rounded),
            ),
            ButtonSegment(
              value: true,
              label: Text(tr('ledger_ent_income')),
              icon: const Icon(Icons.south_west_rounded),
            ),
          ],
          selected: {_income},
          onSelectionChanged: (s) => _setType(s.first),
        ),
        const SizedBox(height: 14),
        TextField(onChanged: (_) => _clearError(), 
          controller: _amount,
          autofocus: widget.initial == null,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: amountFormatters,
          decoration: InputDecoration(
            labelText: tr('ledger_ent_amount'),
            prefixText: '₹ ',
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: ValueKey('cat-$_income'),
          itemHeight: null,
          isExpanded: true,
          initialValue: categories.contains(_category)
              ? _category
              : categories.first,
          menuMaxHeight: 260,
          decoration: InputDecoration(labelText: tr('ledger_ent_category')),
          items: [
            for (final cat in categories)
              DropdownMenuItem(value: cat, child: Text(_cat(cat))),
          ],
          onChanged: (v) => setState(() => _category = v ?? _category),
        ),
        const SizedBox(height: 12),
        ExpansionTile(
          title: Text(widget.initial == null
              ? tr('ledger_ent_add_details')
              : tr('ledger_ent_details')),
          subtitle: Text(_dmy(_date)),
          tilePadding: EdgeInsets.zero,
          initiallyExpanded: widget.initial != null,
          children: [
            DateSelector(
              label: tr('ledger_ent_date'),
              value: _date,
              firstYear: 2000,
              onChanged: (d) => setState(() => _date = d),
            ),
            const SizedBox(height: 12),
            TextField(onChanged: (_) => _clearError(), 
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: tr('ledger_ent_desc'),
              ),
            ),
            const SizedBox(height: 12),
            TextField(onChanged: (_) => _clearError(), 
              controller: _notes,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(labelText: tr('ledger_ent_notes')),
            ),
          ],
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _save,
          child: Text(widget.initial == null
              ? tr('ledger_ent_save')
              : tr('ledger_ent_save_changes')),
        ),
      ],
    );
  }
}
