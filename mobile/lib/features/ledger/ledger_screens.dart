import '../../shared/product_scan.dart';
import 'package:monova_app/core/input_rules.dart';
import 'package:flutter/material.dart';

import '../../core/data_revision.dart';

import '../../shared/calendar_nav.dart';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/bill_scanner.dart';
import '../../core/contacts_picker.dart';
import '../tools/contact_picker_sheet.dart';
import '../../core/credit_ledger.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/rate_input.dart';
import '../../core/rate_units.dart';
import '../../core/share_text.dart';
import '../../core/ledger_activity.dart';
import '../../core/rate_presets.dart';
import 'ledger_extras.dart';
import 'settle_preview.dart';
import 'credit_bill_entry_form.dart';
import '../../core/ui/monova_components.dart';
import '../../core/i18n_ledger_extra.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../core/activity_alerts.dart';
import '../../shared/date_inputs.dart';

String _id() => DateTime.now().microsecondsSinceEpoch.toString();

/// The bill's day, followed by the time it was entered when that is known (for example "12 Dec 2026 15:04").
String _billWhen(CreditBill b) {
  final t = b.enteredAt;
  if (t == null) return dayLabel(b.date);
  return '${dayLabel(b.date)} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

String _dateText(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String _monthLabel(String key) {
  final parts = key.split('-');
  final month = int.parse(parts[1]);
  return '${tr('mcal_m_$month')} ${parts[0]}';
}

/// Credit book for shops: customers, the bills given on credit, payments, and interest calculated day by day.
class LedgerScreen extends StatefulWidget {
  const LedgerScreen({super.key, this.draftName, this.supplier = false, this.loadAccounts = CreditLedgerStore.load});
  final Future<List<CreditAccount>> Function() loadAccounts;
  final String? draftName;
  final bool supplier;

  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  List<CreditAccount> _accounts = [];

  /// null = all customers; otherwise only customers with this status.
  AccountStatus? _filter;
  bool _loaded = false;
  Object? _loadError;
  final _search = TextEditingController();
  String get _query => _search.text;
  bool _addingPerson = false;

  @override
  void initState() {
    super.initState();
    dataRevision.addListener(_refreshQuietly);
    _reload().then((_) {
      if (!mounted || _loadError != null || widget.draftName == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          _newCustomer(name: widget.draftName!, supplier: widget.supplier);
        }
      });
    });
  }

  @override
  void dispose() {
    _search.dispose();
    dataRevision.removeListener(_refreshQuietly);
    super.dispose();
  }

  /// Reloads when data is saved anywhere (for example by voice), without the loading spinner.
  Future<void> _refreshQuietly() async {
    try {
      final accounts = await widget.loadAccounts();
      if (mounted) setState(() => _accounts = accounts);
    } catch (_) {
      // The list keeps what it showed; a failed background refresh must not hide it.
    }
  }

  Future<void> _reload() async {
    if (mounted)
      setState(() {
        _loadError = null;
        _loaded = false;
      });
    try {
      final accounts = await widget.loadAccounts();
      if (mounted) {
        setState(() {
          _accounts = accounts;
          _loaded = true;
        });
      }
    } catch (e, stack) {
      debugPrint('Customer book load failed: $e\n$stack');
      if (mounted)
        setState(() {
          _loadError = e;
          _loaded = true;
        });
    }
  }

  Future<void> _newCustomer({String name = '', bool supplier = false}) async {
    if (_addingPerson) return;
    _addingPerson = true;
    try {
      final account = await FormSheet.show<CreditAccount>(
        context,
        title: tr('ledger_led_add_title'),
        child: _AccountForm(name: name, supplier: supplier),
      );
      if (account == null) return;
      final updated = [...await CreditLedgerStore.load(), account];
      await CreditLedgerStore.save(updated);
      if (mounted) setState(() => _accounts = updated);
      await recordPersonAdded(
        id: 'ledger|${account.id}',
        name: account.name,
        route: '/ledger/${account.id}',
      );
    } finally {
      _addingPerson = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final today = dateOnly(DateTime.now());
    final shown = _accounts
        .where(
          (a) =>
              a.name.toLowerCase().contains(_query.trim().toLowerCase()) &&
              (_filter == null || accountStatusOn(a, today) == _filter) &&
              (_filter != AccountStatus.settled || a.bills.isNotEmpty || a.payments.isNotEmpty),
        )
        .toList();
    final receivable = _accounts
        .where((a) => !a.iOwe)
        .fold<int>(0, (sum, a) => sum + accountTotalCents(a, today));
    final payable = _accounts
        .where((a) => a.iOwe)
        .fold<int>(0, (sum, a) => sum + accountTotalCents(a, today));
    // Split the total by status: what is pending, what is overdue, and how many people are settled.
    var pendingCents = 0;
    var overdueCents = 0;
    var settledCount = 0;
    for (final a in _accounts) {
      final amount = computeStatement(a, today).totalCents;
      switch (accountStatusOn(a, today)) {
        case AccountStatus.overdue:
          overdueCents += amount;
        case AccountStatus.pending:
          pendingCents += amount;
        case AccountStatus.settled:
          // A new customer with nothing recorded is not "settled": it has no balance yet.
          if (a.bills.isNotEmpty || a.payments.isNotEmpty) settledCount++;
      }
    }
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(tr('ux_people')),
        actions: [
          if (_loaded && _accounts.isEmpty)
            IconButton(
              tooltip: tr('ledger_led_activity'),
              onPressed: () => context.push('/ledger-activity'),
              icon: const Icon(Icons.history_rounded),
            ),
        ],
      ),
      body: !_loaded
          ? const LoadingBox()
          : _loadError != null
          ? ErrorState(error: _loadError!, onRetry: _reload)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: [
                if (_accounts.isNotEmpty) ...[
                  Row(
                    children: [
                      Expanded(
                        child: MonovaStatTile(
                          label: tr('home_to_receive'),
                          value: money(receivable / 100),
                          color: c.income,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: MonovaStatTile(
                          label: tr('home_to_pay'),
                          value: money(payable / 100),
                          color: c.expense,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: MonovaStatTile(
                          label: tr('ledger_led_pending'),
                          value: money(pendingCents / 100),
                          color: c.accentStart,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: MonovaStatTile(
                          label: tr('ledger_led_overdue'),
                          value: money(overdueCents / 100),
                          color: c.expense,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: MonovaStatTile(
                          label: tr('ledger_led_settled'),
                          value:
                              '$settledCount ${settledCount == 1 ? tr('ledger_led_person') : tr('ledger_led_people')}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  MonovaActionRow(
                    primary: MonovaAction(
                      label: tr('ledger_led_add_person'),
                      icon: Icons.person_add_alt_1_rounded,
                      onPressed: _loaded ? _newCustomer : null,
                    ),
                    secondary: [
                      MonovaAction(
                        label: tr('ledger_led_activity'),
                        icon: Icons.history_rounded,
                        onPressed: () => context.push('/ledger-activity'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(tr('ledger_ent_all')),
                        selected: _filter == null,
                        onSelected: (_) => setState(() => _filter = null),
                      ),
                      for (final s in AccountStatus.values)
                        ChoiceChip(
                          label: Text(accountStatusLabel(s)),
                          selected: _filter == s,
                          onSelected: (_) => setState(() => _filter = s),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_accounts.length > 3 || _query.isNotEmpty)
                    TextField(
                      controller: _search,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: tr('ledger_led_search'),
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isEmpty ? null : IconButton(
                          tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
                          onPressed: () => setState(_search.clear),
                          icon: const Icon(Icons.clear_rounded),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                ],
                if (_accounts.isEmpty)
                  EmptyState(
                    icon: Icons.menu_book_rounded,
                    title: tr('ledger_led_none'),
                    message: tr('simple_ledger_help'),
                    actionLabel: tr('ledger_led_add_first'),
                    onAction: _newCustomer,
                  )
                else if (shown.isEmpty)
                  Center(child: Text(tr('ledger_vault_no_match'), textAlign: TextAlign.center))
                else
                  MonovaRecordGroup(
                    children: [
                      for (final a in shown)
                        MonovaRecordRow(
                          letter: a.name.isEmpty ? '?' : a.name.characters.first,
                          title: a.name,
                          subtitle:
                              '${tr(a.iOwe ? 'ledger_led_supplier' : 'ledger_led_customer')} · ${a.bills.isEmpty && a.payments.isEmpty ? tr('ledger_led_no_balance') : accountStatusLabel(accountStatusOn(a, today))}' +
                              (a.annualRatePercent > 0
                                  ? ' · ${tr('ledger_led_stmt_interest')} ${money(computeStatement(a, today).interestCents / 100)}'
                                  : ''),
                          amount: money(
                            computeStatement(a, today).totalCents / 100,
                          ),
                          amountColor:
                              accountStatusOn(a, today) == AccountStatus.overdue
                              ? c.expense
                              : c.ink,
                          onTap: () async {
                            await context.push('/ledger/${a.id}');
                            await _reload();
                          },
                          trailing: IconButton(
                            tooltip: tr('ledger_led_del_tip'),
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: c.muted,
                              size: 20,
                            ),
                            onPressed: () async {
                              if (await confirmDeleteCustomer(context, a))
                                await _reload();
                            },
                          ),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }
}

class _CustomerTile extends StatelessWidget {
  const _CustomerTile({
    required this.account,
    required this.today,
    required this.onTap,
    required this.onDelete,
  });

  final CreditAccount account;
  final DateTime today;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final s = computeStatement(account, today);
    final total = accountTotalCents(account, today);
    return MonovaCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: c.aurora,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Text(
                account.name.isEmpty ? '?' : account.name[0].toUpperCase(),
                style: TextStyle(
                  color: c.onAccent,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  account.annualRatePercent == 0
                      ? '${account.iOwe ? tr('ledger_led_supplier') : tr('ledger_led_customer')} · ${tr('ledger_pc_no_interest')}'
                      : trf('ledger_led_tile_line', {
                          'kind': account.iOwe
                              ? tr('ledger_led_supplier')
                              : tr('ledger_led_customer'),
                          'billed': money(s.totalBilledCents / 100),
                          'paid': money(s.totalPaidCents / 100),
                          'interest': money(s.interestCents / 100),
                        }),
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                money(total / 100),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: total > 0 ? c.expense : c.income,
                ),
              ),
              Text(
                total > 0
                    ? (account.iOwe
                          ? tr('ledger_led_to_pay')
                          : tr('ledger_led_to_receive'))
                    : (total < 0
                          ? (account.iOwe
                                ? tr('ledger_led_extra_paid')
                                : tr('ledger_led_advance'))
                          : tr('ledger_led_settled_word')),
                style: TextStyle(color: c.muted, fontSize: 11),
              ),
            ],
          ),
          IconButton(
            tooltip: tr('ledger_led_del_customer'),
            icon: Icon(Icons.delete_outline_rounded, color: c.muted),
            onPressed: () => onDelete(),
          ),
        ],
      ),
    );
  }
}

class _AccountForm extends StatefulWidget {
  const _AccountForm({this.initial, this.name = '', this.supplier = false});
  final String name;
  final bool supplier;

  final CreditAccount? initial;

  @override
  State<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<_AccountForm> {
  late final _name = TextEditingController(text: widget.initial?.name ?? widget.name);
  late final _phone = TextEditingController(text: widget.initial?.phone ?? '');

  /// Fills the name and phone from one of the phone's contacts.
  Future<void> _pickContact() async {
    final messenger = ScaffoldMessenger.of(context);
    final List<PickedContact> contacts;
    try {
      contacts = await loadContacts();
    } on ContactsException catch (e) {
      await showContactsProblem(context, e.message);
      return;
    } catch (e) {
      await showContactsProblem(
        context,
        trf('ledger_led_contacts_err', {'e': e}),
      );
      return;
    }
    if (!mounted) return;
    final picked = await FormSheet.show<List<PickedContact>>(
      context,
      title: tr('ledger_led_pick_person'),
      child: ContactPickerSheet(contacts: contacts, singleSelect: true),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    setState(() {
      _name.text = picked.first.name;
      _phone.text = picked.first.phone;
    });
  }

  late final _rate = TextEditingController(
    text: plainRate(widget.initial?.annualRatePercent ?? 0),
  );
  late bool _useInterest = (widget.initial?.annualRatePercent ?? 0) > 0;
  late bool _iOwe = widget.initial?.iOwe ?? widget.supplier;
  RateUnit _unit = RateUnit.percentYear;

  /// The rate as a yearly percentage, whatever unit the person chose.
  double? get _annualRate {
    final typed = double.tryParse(_rate.text.trim());
    return typed == null ? null : toAnnualPercent(typed, _unit);
  }

  String _rateHelp() {
    final r = _annualRate;
    if (r == null) return tr('ledger_led_rate_help0');
    return trf('ledger_led_rate_help1', {'r': (r / 365).toStringAsFixed(4)});
  }

  late int _creditDays = widget.initial?.creditDays ?? 0;
  late int _creditMonths = widget.initial?.creditMonths ?? 1;
  late String _method =
      widget.initial?.interestMethod ?? CreditAccount.perBillInterest;
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _rate.dispose();
    super.dispose();
  }

  void _save() {
    final rate = _useInterest ? _annualRate : 0.0;
    if (_name.text.trim().isEmpty) {
      setState(() => _error = tr('ledger_led_err_name'));
      return;
    }
    if (rate == null ||
        !rate.isFinite ||
        rate < 0 ||
        rate > 120 ||
        (_useInterest && rate == 0)) {
      setState(() => _error = tr('ledger_led_err_rate'));
      return;
    }
    final initial = widget.initial;
    Navigator.of(context).pop(
      initial == null
          ? CreditAccount(
              id: _id(),
              name: _name.text.trim(),
              phone: _phone.text.trim(),
              iOwe: _iOwe,
              annualRatePercent: rate,
              compound: false,
              interestMethod: _method,
              creditDays: _creditDays,
              creditMonths: _creditMonths,
              bills: const [],
              payments: const [],
            )
          : initial.copyWith(
              name: _name.text.trim(),
              phone: _phone.text.trim(),
              iOwe: _iOwe,
              annualRatePercent: rate,
              compound: false,
              interestMethod: _method,
              creditDays: _creditDays,
              creditMonths: _creditMonths,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(tr('ledger_led_customer'))),
            ButtonSegment(value: true, label: Text(tr('ledger_led_supplier'))),
          ],
          selected: {_iOwe},
          onSelectionChanged:
              widget.initial == null ||
                  (widget.initial!.bills.isEmpty &&
                      widget.initial!.payments.isEmpty)
              ? (value) => setState(() => _iOwe = value.first)
              : null,
        ),
        const SizedBox(height: 12),

        OutlinedButton.icon(
          onPressed: _pickContact,
          icon: const Icon(Icons.contacts_rounded, size: 18),
          label: Text(tr('ledger_led_pick_contacts')),
        ),

        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          textInputAction: TextInputAction.next,
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: "${tr('ledger_led_name')} *",
            errorText: _error == tr('ledger_led_err_name') ? _error : null,
          ),
        ),
        const SizedBox(height: 12),

        TextField(onChanged: (_) => _clearError(), 
          textInputAction: TextInputAction.done,
          controller: _phone,
          keyboardType: TextInputType.phone,
          inputFormatters: phoneFormatters,
          decoration: InputDecoration(labelText: tr('ledger_led_phone_opt')),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('safe_interest')),
          subtitle: _useInterest ? null : Text(tr('ledger_pc_no_interest')),
          value: _useInterest,
          onChanged: (v) => setState(() {
            _useInterest = v;
            _error = null;
          }),
        ),
        if (_useInterest) ...[
          if (_unit == RateUnit.percentYear) ...[
            RatePresets(controller: _rate, onPicked: () => setState(() {})),
            const SizedBox(height: 10),
          ],
          RateInput(
            controller: _rate,
            unit: _unit,
            onUnitChanged: (u) => setState(() => _unit = u),
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 6),
          Text(_rateHelp(), style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 8),
        ],
        ExpansionTile(
          maintainState: true,
          title: Text(tr('safe_optional')),
          children: [
            const SizedBox(height: 4),
            Text(
              tr('ledger_led_due_q'),
              style: TextStyle(color: c.muted, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    itemHeight: null,
                    initialValue: _creditMonths,
                    decoration: InputDecoration(
                      labelText: tr('ledger_led_months'),
                    ),
                    items: [
                      for (var m = 0; m <= 24; m++)
                        DropdownMenuItem(
                          value: m,
                          child: Text(
                            '$m ${m == 1 ? tr('ledger_led_w_month') : tr('ledger_led_w_months')}',
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _creditMonths = v ?? 0),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    itemHeight: null,
                    initialValue: _creditDays,
                    decoration: InputDecoration(
                      labelText: tr('ledger_led_days'),
                    ),
                    items: [
                      for (var d = 0; d <= 30; d++)
                        DropdownMenuItem(
                          value: d,
                          child: Text(
                            '$d ${d == 1 ? tr('ledger_led_w_day') : tr('ledger_led_w_days')}',
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _creditDays = v ?? 0),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              creditPeriodLabel(_creditMonths, _creditDays),
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
            const SizedBox(height: 12),
            if (_useInterest) ...[
              Text(
                tr('ledger_led_how_interest'),
                style: TextStyle(color: c.muted, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(tr('ledger_led_m_bill_days')),
                    selected: _method == CreditAccount.perBillInterest,
                    onSelected: (_) =>
                        setState(() => _method = CreditAccount.perBillInterest),
                  ),
                  ChoiceChip(
                    label: Text(tr('ledger_led_m_whole')),
                    selected: _method == CreditAccount.wholeBillInterest,
                    onSelected: (_) => setState(
                      () => _method = CreditAccount.wholeBillInterest,
                    ),
                  ),
                  ChoiceChip(
                    label: Text(tr('ledger_led_m_dates')),
                    selected: _method == CreditAccount.atBillDatesInterest,
                    onSelected: (_) => setState(
                      () => _method = CreditAccount.atBillDatesInterest,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                _method == CreditAccount.wholeBillInterest
                    ? tr('ledger_led_expl_whole')
                    : _method == CreditAccount.atBillDatesInterest
                    ? tr('ledger_led_expl_dates')
                    : tr('ledger_led_expl_bill_days'),
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
            ],
          ],
        ),
        FormErrorLine(_error == tr('ledger_led_err_name') ? null : _error, gap: 8),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _save,
          child: Text(
            widget.initial == null
                ? tr('ledger_led_save_person')
                : tr('ledger_ent_save_changes'),
          ),
        ),
      ],
    );
  }
}

class LedgerAccountScreen extends StatefulWidget {
  const LedgerAccountScreen({
    super.key,
    required this.id,
    this.loadAccounts = CreditLedgerStore.load,
  });
  final Future<List<CreditAccount>> Function() loadAccounts;

  final String id;

  @override
  State<LedgerAccountScreen> createState() => _LedgerAccountScreenState();
}

class _LedgerAccountScreenState extends State<LedgerAccountScreen> {
  bool _entryOpen = false;
  Future<void> _entry(Future<void> Function() action) async {
    if (_entryOpen) return;
    _entryOpen = true;
    try {
      await action();
    } finally {
      _entryOpen = false;
    }
  }

  CreditAccount? _account;
  bool _loaded = false;
  DateTime _asOf = dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    dataRevision.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    dataRevision.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final all = await widget.loadAccounts();
    final matches = all.where((a) => a.id == widget.id).toList();
    if (mounted) {
      setState(() {
        _account = matches.isEmpty ? null : matches.first;
        _loaded = true;
      });
    }
  }

  Future<void> _save(CreditAccount updated) async {
    setState(() => _account = updated);
    final all = await CreditLedgerStore.load();
    await CreditLedgerStore.save([
      for (final a in all) a.id == updated.id ? updated : a,
    ]);
  }

  Future<void> _addBill() => _entry(() async {
    final account = _account;
    if (account == null) return;
    final bill = await FormSheet.show<CreditBill>(
      context,
      title: account.iOwe
          ? tr('ledger_led_bill_from_supplier')
          : tr('ledger_led_bill_to_customer'),
      child: CreditBillEntryForm(
        defaultBiller: account.name,
        chargesInterest: account.annualRatePercent > 0,
      ),
    );
    if (bill == null) return;
    await _save(account.copyWith(bills: [...account.bills, bill]));
    await LedgerActivityStore.add(
      LedgerActivity(
        at: DateTime.now(),
        who: await LedgerActivityStore.whoNow(),
        action: 'added',
        kind: 'bill',
        customer: account.name,
        label: _billLabel(bill),
        reason: '',
      ),
    );
  });

  Future<void> _addPayment() => _entry(() async {
    final account = _account;
    if (account == null) return;
    final payment = await FormSheet.show<CreditPayment>(
      context,
      title: account.iOwe
          ? tr('ledger_led_pay_to_supplier')
          : tr('ledger_led_pay_from_customer'),
      child: _PaymentForm(bills: account.bills),
    );
    if (payment == null) return;
    await _save(account.copyWith(payments: [...account.payments, payment]));
    await LedgerActivityStore.add(
      LedgerActivity(
        at: DateTime.now(),
        who: await LedgerActivityStore.whoNow(),
        action: 'added',
        kind: 'payment',
        customer: account.name,
        label:
            'Payment ${money(payment.cents / 100)} on ${dayLabel(payment.date)}',
        reason: '',
      ),
    );
  });

  Future<void> _editTerms() async {
    final account = _account;
    if (account == null) return;
    final updated = await FormSheet.show<CreditAccount>(
      context,
      title: tr('ledger_led_edit_person'),
      child: _AccountForm(initial: account),
    );
    if (updated != null) await _save(updated);
  }

  Future<void> _deleteCustomer() async {
    final account = _account;
    if (account == null) return;
    if (!await confirmDeleteCustomer(context, account)) return;
    if (mounted) context.pop();
  }

  Future<void> _pickAsOf() async {
    final picked = await pickDate(
      context: context,
      initialDate: _asOf,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (picked != null) setState(() => _asOf = dateOnly(picked));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final account = _account;
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(account?.name ?? tr('ledger_led_person_default')),
        actions: [
          if (account != null) ...[
            IconButton(
              tooltip: tr('ledger_led_share'),
              icon: const Icon(Icons.share_rounded),
              onPressed: () => _shareStatement(account),
            ),
            IconButton(
              tooltip: tr('ledger_led_edit_terms_tip'),
              icon: const Icon(Icons.tune_rounded),
              onPressed: _editTerms,
            ),
            IconButton(
              tooltip: tr('ledger_led_del_person_tip'),
              icon: Icon(Icons.delete_outline_rounded, color: c.expense),
              onPressed: _deleteCustomer,
            ),
          ],
        ],
      ),
      bottomNavigationBar: account == null
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                child: MonovaFieldPair(
                  first: FilledButton.icon(
                    onPressed: _addPayment,
                    icon: const Icon(Icons.payments_rounded),
                    label: Text(tr(account.iOwe ? 'ledger_led_money_paid' : 'ledger_led_money_received')),
                  ),
                  second: OutlinedButton.icon(
                    onPressed: _addBill,
                    icon: const Icon(Icons.receipt_long_rounded),
                    label: Text(tr(account.iOwe ? 'ledger_led_bill_received' : 'ledger_led_bill_given')),
                  ),
                ),
              ),
            ),
      body: !_loaded
          ? const LoadingBox()
          : account == null
          ? EmptyState(
              icon: Icons.menu_book_rounded,
              title: tr('ledger_led_not_found'),
              message: tr('ledger_led_not_found_msg'),
            )
          : _body(context, account),
    );
  }

  Widget _body(BuildContext context, CreditAccount account) {
    final c = context.monova;
    final s = computeStatement(account, _asOf);
    final months = s.interestByMonth.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final method = account.interestMethod;
    final whole = method == CreditAccount.wholeBillInterest;
    final atDates = method == CreditAccount.atBillDatesInterest;
    final wb = whole
        ? wholeBillBreakdowns(account, _asOf)
        : const <BillBreakdown>[];
    final steps = atDates
        ? billDateSettlement(account, _asOf)
        : const <SettlementStep>[];
    final billsUpTo = account.bills.where(
      (b) => !dateOnly(b.date).isAfter(dateOnly(_asOf)),
    );
    final paymentsUpTo = account.payments.where(
      (p) => !dateOnly(p.date).isAfter(dateOnly(_asOf)),
    );
    final totalNow = whole
        ? wb.fold<int>(0, (x, b) => x + b.openCents)
        : atDates
        ? (steps.isEmpty ? 0 : steps.last.balanceCents)
        : s.totalCents;
    final billsNow = whole
        ? wb.fold<int>(0, (x, b) => x + b.bill.finalCents)
        : atDates
        ? billsUpTo.fold<int>(0, (x, b) => x + b.finalCents)
        : s.totalBilledCents;
    final interestNow = whole
        ? wb.fold<int>(0, (x, b) => x + b.interestCents)
        : atDates
        ? steps
              .where((st) => st.interestCents > 0)
              .fold<int>(0, (x, st) => x + st.interestCents)
        : s.interestCents;
    final paidNow = whole
        ? wb.fold<int>(0, (x, b) => x + b.paidCents)
        : atDates
        ? paymentsUpTo.fold<int>(0, (x, p) => x + p.cents)
        : s.totalPaidCents;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        MonovaCard(
          gradient: c.hero,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      trf('ledger_led_final_on', {'d': _dateText(_asOf)}),
                      style: TextStyle(
                        color: c.onAccent.withValues(alpha: 0.9),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: tr('ledger_led_change_date'),
                    onPressed: _pickAsOf,
                    icon: Icon(Icons.edit_calendar_rounded, color: c.onAccent),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      money(totalNow / 100),
                      style: TextStyle(
                        color: c.onAccent,
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: tr('ledger_led_copy_final'),
                    icon: Icon(Icons.copy_rounded, color: c.onAccent),
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(
                          text:
                              '${account.name}: ${money(totalNow / 100)} on ${_dateText(_asOf)}',
                        ),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(tr('ledger_led_copied'))),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _sum(tr('ledger_led_bills'), money(billsNow / 100), c),
              if (account.annualRatePercent > 0)
                _sum(
                  whole
                      ? trf('ledger_led_int_whole', {
                          'rate': account.annualRatePercent,
                        })
                      : trf('ledger_led_int_so_far', {
                          'rate': account.annualRatePercent,
                        }),
                  money(interestNow / 100),
                  c,
                ),
              _sum(tr('ledger_led_paid_so_far'), money(paidNow / 100), c),
              if (account.annualRatePercent > 0)
                _sum(tr('ledger_led_how_interest'), switch (account
                    .interestMethod) {
                  CreditAccount.wholeBillInterest => tr('ledger_led_m_whole'),
                  CreditAccount.atBillDatesInterest => tr('ledger_led_m_dates'),
                  _ => tr('ledger_led_m_bill_days'),
                }, c),
            ],
          ),
        ),
        const SizedBox(height: 12),
        MonovaCard(
          padding: const EdgeInsets.all(14),
          child: Text(
            account.annualRatePercent == 0
                ? tr('ledger_pc_no_interest')
                : account.compound
                ? tr('ledger_led_simple_note')
                : tr('ledger_led_pay_order'),
            style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
          ),
        ),
        const SizedBox(height: 16),
        ExpansionTile(
          maintainState: true,
          title: Text(tr('simple_more')),
          tilePadding: EdgeInsets.zero,
          children: [
            OutlinedButton.icon(
              onPressed: () => FormSheet.show<void>(
                context,
                title: tr('ledger_led_estimate_title'),
                child: SettlementEstimateSheet(
                  account: account,
                  initialDate: _asOf,
                ),
              ),
              icon: const Icon(Icons.calculate_rounded),
              label: Text(tr('ledger_led_estimate_btn')),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => _settleAll(account, onDate: DateTime.now()),
              icon: const Icon(Icons.bolt_rounded),
              label: Text(tr('ledger_led_settle_now')),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _settleAll(account),
              icon: const Icon(Icons.event_available_rounded),
              label: Text(tr('ledger_led_settle_other')),
            ),
            const SizedBox(height: 16),
          ],
        ),
        if (atDates && account.bills.isNotEmpty) ...[
          Text(
            tr('ledger_led_bills'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final b in ([
            ...account.bills,
          ]..sort((x, y) => x.date.compareTo(y.date)))) ...[
            MonovaCard(
              padding: const EdgeInsets.all(12),
              onTap: () => _viewBill(account, b),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_billWhen(b)} · ${b.billerName.isEmpty ? creditDescriptionText(b.description) : b.billerName}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    money(b.finalCents / 100),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.muted),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 16),
        ],
        if (account.payments.isNotEmpty) ...[
          Text(
            tr('ledger_led_payments'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final p in ([
            ...account.payments,
          ]..sort((x, y) => y.date.compareTo(x.date)))) ...[
            MonovaCard(
              padding: const EdgeInsets.all(12),
              onTap: () => _editPayment(account, p),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${dayLabel(p.date)} · ${p.note.isEmpty ? tr('ledger_led_payment_word') : ledgerNoteText(p.note)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          _paymentSubtitle(account, p),
                          style: TextStyle(color: c.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    money(p.cents / 100),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  IconButton(
                    tooltip: tr('ledger_led_del_payment'),
                    icon: Icon(Icons.delete_outline_rounded, color: c.muted),
                    onPressed: () => _deletePayment(account, p),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 16),
        ],
        if (atDates && steps.isNotEmpty) ...[
          Text(
            tr('ledger_led_steps'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final st in steps) ...[
            MonovaCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${dayLabel(st.date)} · ${st.label}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          st.amountCents != 0
                              ? trf('ledger_led_amount_line', {
                                  'v': money(st.amountCents.abs() / 100),
                                })
                              : trf('ledger_led_interest_added', {
                                  'v': money(st.interestCents / 100),
                                }),
                          style: TextStyle(color: c.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    trf('ledger_led_balance', {
                      'v': money(st.balanceCents / 100),
                    }),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 16),
        ],
        if (account.bills.isNotEmpty && !atDates) ...[
          Text(
            tr('ledger_led_each_bill'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final b in (whole ? wb : billBreakdowns(account, _asOf, s))) ...[
            MonovaCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_billWhen(b.bill)} · ${b.bill.billerName.isEmpty ? creditDescriptionText(b.bill.description) : b.bill.billerName}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        b.closedOn != null
                            ? trf('ledger_led_settled_on', {
                                'd': dayLabel(b.closedOn!),
                              })
                            : accountStatusLabel(
                                billStatusOn(account, b, _asOf),
                              ),
                        style: TextStyle(
                          color: b.closedOn != null
                              ? c.income
                              : (billStatusOn(account, b, _asOf) ==
                                        AccountStatus.overdue
                                    ? c.expense
                                    : c.warning),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    trf('ledger_led_bill_line', {
                      'bill': money(b.bill.finalCents / 100),
                      'paid': money(b.paidCents / 100),
                      'open': money(b.openCents / 100),
                    }),
                    style: TextStyle(color: c.muted, fontSize: 12),
                  ),
                  if (account.annualRatePercent > 0)
                    Text(
                      trf('ledger_led_days_line', {
                        'days': b.daysOpen,
                        'i': money(b.interestCents / 100),
                        'rate': account.annualRatePercent,
                      }),
                      style: TextStyle(color: c.muted, fontSize: 12),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 16),
        ],
        if (!whole && !atDates) ...[
          Text(
            tr('ledger_led_day_by_day'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (s.days.where((d) => !d.date.isAfter(_asOf)).isEmpty)
            Text(tr('ledger_led_no_entries'), style: TextStyle(color: c.muted))
          else
            for (final day in s.days.where((d) => !d.date.isAfter(_asOf))) ...[
              _dayCard(account, day, c),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 8),
          Text(
            tr('ledger_led_tap_hint'),
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
          const SizedBox(height: 16),
          if (account.annualRatePercent > 0) ...[
            Text(
              tr('ledger_led_int_by_month'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (months.isEmpty)
              Text(
                tr('ledger_led_int_starts'),
                style: TextStyle(color: c.muted),
              )
            else
              MonovaCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (final m in months)
                      ListTile(
                        dense: true,
                        title: Text(_monthLabel(m.key)),
                        trailing: Text(
                          money(m.value / 100),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ],
      ],
    );
  }

  /// Subtitle of a payment tile: which bill it is against, and how often it was edited.
  String _paymentSubtitle(CreditAccount account, CreditPayment p) {
    final against = p.billId.isEmpty
        ? tr('ledger_led_against_oldest')
        : trf('ledger_led_against', {
            'bill': _billNameFor(account, p.billId) ?? tr('ledger_led_a_bill'),
          });
    final edited = p.edits.isEmpty
        ? ''
        : ' · ${trf('ledger_led_edited', {'n': p.edits.length, 'times': p.edits.length == 1 ? tr('ledger_led_w_time') : tr('ledger_led_w_times')})}';
    return '$against$edited';
  }

  /// The biller (or description) of the bill with this id, or null when no such bill exists.
  String? _billNameFor(CreditAccount account, String billId) {
    for (final b in account.bills) {
      if (b.id == billId)
        return b.billerName.isEmpty
            ? creditDescriptionText(b.description)
            : b.billerName;
    }
    return null;
  }

  Future<void> _shareStatement(CreditAccount account) async {
    final s = computeStatement(account, _asOf);
    final b = StringBuffer()
      ..writeln(trf('ledger_led_stmt_title', {'name': account.name}))
      ..writeln(trf('ledger_led_stmt_asof', {'d': _dateText(s.asOf)}))
      ..writeln(
        account.annualRatePercent > 0
            ? trf('ledger_led_stmt_final', {
                'total': money(accountTotalCents(account, _asOf) / 100),
                'bills': money(s.principalCents / 100),
                'interest': money(s.interestCents / 100),
              })
            : '${tr('ledger_led_still_owed')}: ${money(accountTotalCents(account, _asOf) / 100)}',
      )
      ..writeln();
    for (final d in s.days.where((d) => !d.date.isAfter(s.asOf))) {
      b.write(
        '${_dateText(d.date)}: ${tr('ledger_led_stmt_owed')} ${money(d.balanceCents / 100)}',
      );
      if (d.billedCents > 0)
        b.write(
          ', ${tr('ledger_led_stmt_bills')} +${money(d.billedCents / 100)}',
        );
      if (d.paidCents > 0)
        b.write(', ${tr('ledger_led_stmt_paid')} -${money(d.paidCents / 100)}');
      if (d.interestCents > 0)
        b.write(
          ', ${tr('ledger_led_stmt_interest')} +${money(d.interestCents / 100)}',
        );
      b.writeln();
    }
    await shareText(
      b.toString(),
      subject: trf('ledger_led_stmt_title', {'name': account.name}),
    );
  }

  Widget _dayCard(CreditAccount account, DayRow day, MonovaColors c) {
    return MonovaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _dateText(day.date),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                trf('ledger_led_balance', {'v': money(day.balanceCents / 100)}),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          for (final b in day.bills)
            _entryRow(
              title: b.billerName.isEmpty
                  ? (b.description.isEmpty
                        ? tr('ledger_led_bill_word')
                        : creditDescriptionText(b.description))
                  : '${b.billerName}${b.description.isEmpty ? '' : ' - ${creditDescriptionText(b.description)}'}',
              notes: b.notes,
              amount: '+ ${money(b.finalCents / 100)}',
              color: c.expense,
              onTap: () => _viewBill(account, b),
              c: c,
            ),
          for (final p in day.payments)
            _entryRow(
              title: p.note.isEmpty
                  ? tr('ledger_led_payment_word')
                  : trf('ledger_led_payment_note', {
                      'n': ledgerNoteText(p.note),
                    }),
              notes: p.note.isEmpty ? '' : '',
              amount: '- ${money(p.cents / 100)}',
              color: c.income,
              onTap: () => _editPayment(account, p),
              c: c,
            ),
          if (day.interestCents > 0)
            _entryRow(
              title: tr('ledger_led_int_prev'),
              notes: trf('ledger_led_rate_per_day', {
                'rate': account.annualRatePercent,
              }),
              amount: '+ ${money(day.interestCents / 100)}',
              color: c.warning,
              onTap: null,
              c: c,
            ),
        ],
      ),
    );
  }

  Widget _entryRow({
    required String title,
    required String notes,
    required String amount,
    required Color color,
    required VoidCallback? onTap,
    required MonovaColors c,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (notes.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      notes,
                      style: TextStyle(
                        color: c.muted,
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              amount,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
            if (onTap != null)
              Icon(Icons.chevron_right_rounded, color: c.muted, size: 18),
          ],
        ),
      ),
    );
  }

  /// Opens a bill or payment so its notes can be read, changed, or the entry deleted.
  Future<void> _editNotes(
    CreditAccount account, {
    CreditBill? bill,
    CreditPayment? payment,
  }) async {
    final initial = bill?.notes ?? payment?.note ?? '';
    final result = await FormSheet.show<({String notes, bool delete})>(
      context,
      title: bill != null
          ? tr('ledger_led_bill_notes')
          : tr('ledger_led_payment_note_title'),
      child: _NotesForm(initial: initial, isBill: bill != null),
    );
    if (result == null) return;
    if (result.delete) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('ledger_ent_del_title')),
          content: Text(tr('ledger_led_del_stmt')),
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
      if (bill != null) {
        await _save(
          account.copyWith(
            bills: account.bills.where((b) => b.id != bill.id).toList(),
          ),
        );
      } else if (payment != null) {
        await _save(
          account.copyWith(
            payments: account.payments
                .where((p) => p.id != payment.id)
                .toList(),
          ),
        );
      }
      return;
    }
    if (bill != null) {
      await _save(
        account.copyWith(
          bills: [
            for (final b in account.bills)
              b.id == bill.id ? b.copyWith(notes: result.notes) : b,
          ],
        ),
      );
    } else if (payment != null) {
      await _save(
        account.copyWith(
          payments: [
            for (final p in account.payments)
              p.id == payment.id ? p.copyWith(note: result.notes) : p,
          ],
        ),
      );
    }
  }

  /// Asks for a reason, then deletes nothing itself: returns true when the owner confirms.
  /// The deletion is written to the activity log with the reason, who did it, and when.
  Future<bool> _confirmDelete(
    CreditAccount account,
    String kind,
    String label,
  ) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => _ReasonDialog(
        title: kind == 'bill'
            ? tr('ledger_led_del_bill_q')
            : tr('ledger_led_del_payment_q'),
        message: tr('ledger_led_del_log'),
        confirmLabel: tr('common_delete'),
        danger: true,
      ),
    );
    if (reason == null) return false;
    await LedgerActivityStore.add(
      LedgerActivity(
        at: DateTime.now(),
        who: await LedgerActivityStore.whoNow(),
        action: 'deleted',
        kind: kind,
        customer: account.name,
        label: label,
        reason: reason,
      ),
    );
    return true;
  }

  /// Edit a bill's date, biller, description, amount and notes, or delete it.
  Future<void> _editBill(CreditAccount account, CreditBill bill) async {
    final r = await FormSheet.show<Object>(
      context,
      title: tr('ledger_led_edit_bill'),
      child: _BillEditForm(bill: bill),
    );
    if (r == null) return;
    if (r == _deleteSignal) {
      if (!await _confirmDelete(account, 'bill', _billLabel(bill))) return;
      await _save(
        account.copyWith(
          bills: account.bills.where((b) => b.id != bill.id).toList(),
        ),
      );
      return;
    }
    if (r is CreditBill) {
      await LedgerActivityStore.add(
        LedgerActivity(
          at: DateTime.now(),
          who: await LedgerActivityStore.whoNow(),
          action: 'edited',
          kind: 'bill',
          customer: account.name,
          label: _billLabel(r),
          reason: r.edits.isEmpty ? '' : r.edits.last.reason,
        ),
      );
      await _save(
        account.copyWith(
          bills: [for (final b in account.bills) b.id == bill.id ? r : b],
        ),
      );
    }
  }

  /// Edit a payment's date, amount, note and the bill it is against, or delete it.
  Future<void> _editPayment(
    CreditAccount account,
    CreditPayment payment,
  ) async {
    final r = await FormSheet.show<Object>(
      context,
      title: tr('ledger_led_edit_payment'),
      child: _PaymentEditForm(payment: payment, bills: account.bills),
    );
    if (r == null) return;
    if (r == _deleteSignal) {
      if (!await _confirmDelete(
        account,
        'payment',
        'Payment ${money(payment.cents / 100)}',
      ))
        return;
      await _save(
        account.copyWith(
          payments: account.payments.where((p) => p.id != payment.id).toList(),
        ),
      );
      return;
    }
    if (r is CreditPayment) {
      await LedgerActivityStore.add(
        LedgerActivity(
          at: DateTime.now(),
          who: await LedgerActivityStore.whoNow(),
          action: 'edited',
          kind: 'payment',
          customer: account.name,
          label: 'Payment ${money(r.cents / 100)} on ${dayLabel(r.date)}',
          reason: r.edits.isEmpty ? '' : r.edits.last.reason,
        ),
      );
      await _save(
        account.copyWith(
          payments: [
            for (final p in account.payments) p.id == payment.id ? r : p,
          ],
        ),
      );
    }
  }

  /// Bill details first: every field, the amount still owed and interest so far, and the full change history.
  /// Edit and delete are offered from there.
  /// Record one payment that clears everything owed on the chosen date, after a confirmation.
  Future<void> _settleAll(CreditAccount account, {DateTime? onDate}) async {
    // Any date: past, today or future. The amount is worked out for the date chosen.
    final picked =
        onDate ??
        await pickDate(
          context: context,
          initialDate: dateOnly(_asOf),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
          helpText: tr('ledger_led_settle_date'),
        );
    if (picked == null || !mounted) return;
    final settleOn = dateOnly(picked);
    // Only bills dated on or before the settlement day are settled. Bills dated later stay open.
    final dueNow = account.copyWith(
      bills: [
        for (final b in account.bills)
          if (!dateOnly(b.date).isAfter(settleOn)) b,
      ],
    );
    final total = accountTotalCents(dueNow, settleOn);
    if (total <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            trf('ledger_led_nothing_owed', {'d': _dateText(settleOn)}),
          ),
        ),
      );
      return;
    }
    final breakdowns = billBreakdowns(
      dueNow,
      settleOn,
      computeStatement(dueNow, settleOn),
    );
    final excluded = [
      for (final b in account.bills)
        if (dateOnly(b.date).isAfter(settleOn)) b,
    ];
    final choice = await showModalBottomSheet<String>(
      useRootNavigator: true,
      useSafeArea: true,
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SettlePreview(
        settleOn: settleOn,
        rate: account.annualRatePercent,
        breakdowns: breakdowns,
        excluded: excluded,
        totalCents: total,
      ),
    );
    if (choice == 'change') {
      if (mounted) await _settleAll(account);
      return;
    }
    if (choice != 'settle') return;
    final payment = CreditPayment(
      id: _id(),
      date: settleOn,
      cents: total,
      note: 'Full settlement',
    );
    await _save(account.copyWith(payments: [...account.payments, payment]));
    await LedgerActivityStore.add(
      LedgerActivity(
        at: DateTime.now(),
        who: await LedgerActivityStore.whoNow(),
        action: 'settled',
        kind: 'payment',
        customer: account.name,
        label: 'Settled on ${dayLabel(settleOn)}: ${money(total / 100)}',
        reason: '',
      ),
    );
  }

  Future<void> _viewBill(CreditAccount account, CreditBill bill) async {
    final breakdowns = account.interestMethod == CreditAccount.wholeBillInterest
        ? wholeBillBreakdowns(account, _asOf)
        : account.interestMethod == CreditAccount.atBillDatesInterest
        ? const <BillBreakdown>[]
        : billBreakdowns(account, _asOf, computeStatement(account, _asOf));
    BillBreakdown? info;
    for (final b in breakdowns) {
      if (b.bill.id == bill.id) info = b;
    }
    final action = await FormSheet.show<String>(
      context,
      title: tr('ledger_led_bill_details'),
      child: _BillDetail(
        bill: bill,
        info: info,
        chargesInterest: account.annualRatePercent > 0,
      ),
    );
    if (action == 'edit') {
      await _editBill(account, bill);
    } else if (action == 'delete') {
      if (!await _confirmDelete(account, 'bill', _billLabel(bill))) return;
      await _save(
        account.copyWith(
          bills: account.bills.where((b) => b.id != bill.id).toList(),
        ),
      );
    }
  }

  /// Delete a payment after a reason is given. The deletion is kept in the activity log.
  Future<void> _deletePayment(
    CreditAccount account,
    CreditPayment payment,
  ) async {
    if (!await _confirmDelete(
      account,
      'payment',
      'Payment ${money(payment.cents / 100)}',
    ))
      return;
    await _save(
      account.copyWith(
        payments: account.payments.where((p) => p.id != payment.id).toList(),
      ),
    );
  }

  static const _deleteSignal = 'delete-entry';

  Widget _sum(String label, String value, MonovaColors c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: c.onAccent.withValues(alpha: 0.9),
              fontSize: 13,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(color: c.onAccent, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class _PaymentForm extends StatefulWidget {
  const _PaymentForm({this.bills = const []});

  /// The bills this payment can be made against. Empty means no choice is offered.
  final List<CreditBill> bills;

  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  DateTime _date = dateOnly(DateTime.now());
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String _billId = '';
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final amount = double.tryParse(_amount.text.replaceAll(',', '').trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = tr('ledger_led_err_paid'));
      return;
    }
    Navigator.of(context).pop(
      CreditPayment(
        id: _id(),
        date: _date,
        cents: (amount * 100).round(),
        note: _note.text.trim(),
        billId: _billId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), 
          textInputAction: TextInputAction.next,
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: amountFormatters,
          decoration: InputDecoration(
            labelText: tr('ledger_led_amount_paid'),
            prefixText: '₹ ',
          ),
        ),

        ExpansionTile(
          maintainState: true,
          title: Text(tr('simple_more')),
          tilePadding: EdgeInsets.zero,
          children: [
            if (widget.bills.length > 1) ...[
              DropdownButtonFormField<String>(
                isExpanded: true,
                itemHeight: null,
                initialValue: _billId,
                decoration: InputDecoration(
                  labelText: tr('ledger_led_pay_which'),
                ),
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(tr('ledger_led_oldest_default')),
                  ),
                  for (final b in widget.bills)
                    DropdownMenuItem(
                      value: b.id,
                      child: Text(
                        '${_billWhen(b)} · ${b.billerName.isEmpty ? creditDescriptionText(b.description) : b.billerName} · ${money(b.finalCents / 100)}',
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _billId = v ?? ''),
              ),
              const SizedBox(height: 12),
            ],
            DateSelector(
              label: tr('ledger_led_date_paid'),
              value: _date,
              firstYear: 2000,
              onChanged: (d) => setState(() => _date = d),
            ),
            const SizedBox(height: 12),
            TextField(onChanged: (_) => _clearError(), 
              textInputAction: TextInputAction.next,
              controller: _note,
              decoration: InputDecoration(labelText: tr('ledger_led_how_paid')),
            ),
          ],
        ),
        FormErrorLine(_error, gap: 8),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _save,
          child: Text(tr('ledger_led_record_payment')),
        ),
      ],
    );
  }
}

/// Notes for a bill or payment: read, change, or delete.
class _NotesForm extends StatefulWidget {
  const _NotesForm({required this.initial, required this.isBill});

  final String initial;
  final bool isBill;

  @override
  State<_NotesForm> createState() => _NotesFormState();
}

class _NotesFormState extends State<_NotesForm> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          autofocus: true,
          minLines: 3,
          maxLines: 8,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: widget.isBill
                ? tr('ledger_led_notes_for_bill')
                : tr('ledger_led_note_for_payment'),
            alignLabelWithHint: true,
            hintText: tr('ledger_led_remember_hint'),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: () =>
              Navigator.of(context)
                  .pop((notes: _controller.text.trim(), delete: false)),
          child: Text(tr('ledger_led_save_notes')),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => Navigator.of(context).pop((notes: '', delete: true)),
          icon: Icon(Icons.delete_outline_rounded, color: c.expense),
          label: Text(
            tr('ledger_led_del_entry_btn'),
            style: TextStyle(color: c.expense),
          ),
        ),
      ],
    );
  }
}

class _BillEditForm extends StatefulWidget {
  const _BillEditForm({required this.bill});

  final CreditBill bill;

  @override
  State<_BillEditForm> createState() => _BillEditFormState();
}

class _BillEditFormState extends State<_BillEditForm> {
  late DateTime _date = dateOnly(widget.bill.date);
  late final _biller = TextEditingController(text: widget.bill.billerName);
  late final _description = TextEditingController(
    text: widget.bill.description,
  );
  late final _amount = TextEditingController(
    text: (widget.bill.finalCents / 100).toStringAsFixed(2),
  );
  late final _notes = TextEditingController(text: widget.bill.notes);
  final _reason = TextEditingController();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _biller.dispose();
    _description.dispose();
    _amount.dispose();
    _notes.dispose();
    _reason.dispose();
    super.dispose();
  }

  /// A one-line description of the bill's details, used to record what changed.
  static String _describe(CreditBill b) =>
      '${dayLabel(b.date)} · ${b.billerName.isEmpty ? '-' : b.billerName} · ${b.description.isEmpty ? '-' : b.description} · ${money(b.finalCents / 100)}';

  void _save() {
    final amount = parseAmount(_amount.text);
    final reason = _reason.text.trim();
    String? problem;
    if (amount == null) {
      problem = tr('ledger_led_err_bill_final');
    } else if (reason.length < 8) {
      problem = tr('ledger_led_err_reason_bill');
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final cents = (amount! * 100).round();
    final updated = CreditBill(
      id: widget.bill.id,
      date: _date,
      billerName: _biller.text.trim(),
      description: _description.text.trim(),
      amountCents: cents,
      finalCents: cents,
      notes: _notes.text.trim(),
      edits: [
        ...widget.bill.edits,
        BillEdit(
          at: DateTime.now(),
          reason: reason,
          before: _describe(widget.bill),
          after: _describe(
            CreditBill(
              id: widget.bill.id,
              date: _date,
              billerName: _biller.text.trim(),
              description: _description.text.trim(),
              amountCents: cents,
              finalCents: cents,
            ),
          ),
        ),
      ],
    );
    Navigator.pop(context, updated);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final history = widget.bill.edits;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (history.isNotEmpty) ...[
            Text(
              trf('ledger_led_change_hist', {'n': history.length}),
              style: TextStyle(color: c.muted, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            for (final e in history)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  trf('ledger_led_hist', {
                    'd': dayLabel(e.at),
                    'r': e.reason,
                    'b': e.before,
                    'a': e.after,
                  }),
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ),
            const Divider(),
          ],
          DateSelector(
            label: tr('ledger_led_bill_date'),
            value: _date,
            onChanged: (d) => setState(() => _date = d),
          ),
          const SizedBox(height: 12),
          TextField(onChanged: (_) => _clearError(), 
            controller: _biller,
            decoration: InputDecoration(labelText: tr('ledger_led_name_cs')),
          ),
          const SizedBox(height: 12),
          TextField(onChanged: (_) => _clearError(), 
            controller: _description,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: tr('simple_item'),
              suffixIcon: ProductScanButton(controller: _description),
            ),
          ),
          const SizedBox(height: 12),
          TextField(onChanged: (_) => _clearError(), 
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: tr('ledger_led_final_amt')),
          ),
          const SizedBox(height: 12),
          TextField(onChanged: (_) => _clearError(), 
            controller: _notes,
            decoration: InputDecoration(labelText: tr('ledger_ent_notes')),
          ),
          const SizedBox(height: 12),
          TextField(onChanged: (_) => _clearError(), 
            controller: _reason,
            minLines: 2,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: tr('ledger_led_reason_req'),
              hintText: tr('ledger_led_reason_hint_bill'),
            ),
          ),
          FormErrorLine(_error, gap: 8),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _save,
            child: Text(tr('ledger_led_save_reason')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: c.expense),
            onPressed: () =>
                Navigator.pop(context, _LedgerAccountScreenStateDelete.signal),
            icon: const Icon(Icons.delete_outline_rounded),
            label: Text(tr('ledger_led_del_this_bill')),
          ),
        ],
      ),
    );
  }
}

class _PaymentEditForm extends StatefulWidget {
  const _PaymentEditForm({required this.payment, required this.bills});

  final CreditPayment payment;
  final List<CreditBill> bills;

  @override
  State<_PaymentEditForm> createState() => _PaymentEditFormState();
}

class _PaymentEditFormState extends State<_PaymentEditForm> {
  late DateTime _date = dateOnly(widget.payment.date);
  late String _billId = widget.payment.billId;
  late final _amount = TextEditingController(
    text: (widget.payment.cents / 100).toStringAsFixed(2),
  );
  late final _note = TextEditingController(text: widget.payment.note);
  final _reason = TextEditingController();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _reason.dispose();
    super.dispose();
  }

  String _describe(DateTime d, int cents, String note, String billId) {
    final bill = billId.isEmpty
        ? 'oldest open bill'
        : (widget.bills
                  .where((b) => b.id == billId)
                  .map(
                    (b) => b.billerName.isEmpty ? b.description : b.billerName,
                  )
                  .firstOrNull ??
              'a bill');
    return '${dayLabel(d)} · ${money(cents / 100)} · ${note.isEmpty ? '-' : note} · against $bill';
  }

  void _save() {
    final amount = parseAmount(_amount.text);
    final reason = _reason.text.trim();
    String? problem;
    if (amount == null) {
      problem = tr('ledger_led_err_paid');
    } else if (reason.length < 8) {
      problem = tr('ledger_led_err_reason_pay');
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final cents = (amount! * 100).round();
    final note = _note.text.trim();
    final before = _describe(
      widget.payment.date,
      widget.payment.cents,
      widget.payment.note,
      widget.payment.billId,
    );
    final after = _describe(_date, cents, note, _billId);
    Navigator.pop(
      context,
      CreditPayment(
        id: widget.payment.id,
        date: _date,
        cents: cents,
        note: note,
        billId: _billId,
        edits: [
          ...widget.payment.edits,
          BillEdit(
            at: DateTime.now(),
            reason: reason,
            before: before,
            after: after,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final billIds = {for (final b in widget.bills) b.id};
    final history = widget.payment.edits;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (history.isNotEmpty) ...[
            Text(
              trf('ledger_led_change_hist', {'n': history.length}),
              style: TextStyle(color: c.muted, fontWeight: FontWeight.w700),
            ),
            for (final e in history)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 4),
                child: Text(
                  trf('ledger_led_hist', {
                    'd': dayLabel(e.at),
                    'r': e.reason,
                    'b': e.before,
                    'a': e.after,
                  }),
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ),
            const Divider(),
          ],
          if (widget.bills.isNotEmpty) ...[
            DropdownButtonFormField<String>(
              isExpanded: true,
              itemHeight: null,
              initialValue: billIds.contains(_billId) ? _billId : '',
              decoration: InputDecoration(
                labelText: tr('ledger_led_pay_which'),
              ),
              items: [
                DropdownMenuItem(
                  value: '',
                  child: Text(tr('ledger_led_oldest_default')),
                ),
                for (final b in widget.bills)
                  DropdownMenuItem(
                    value: b.id,
                    child: Text(
                      '${_billWhen(b)} · ${b.billerName.isEmpty ? creditDescriptionText(b.description) : b.billerName} · ${money(b.finalCents / 100)}',
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _billId = v ?? ''),
            ),
            const SizedBox(height: 12),
          ],
          DateSelector(
            label: tr('ledger_led_date_paid'),
            value: _date,
            onChanged: (d) => setState(() => _date = d),
          ),
          const SizedBox(height: 12),
          TextField(onChanged: (_) => _clearError(), 
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: tr('ledger_led_amount_paid_rs'),
            ),
          ),
          const SizedBox(height: 12),
          TextField(onChanged: (_) => _clearError(), 
            controller: _note,
            decoration: InputDecoration(labelText: tr('ledger_led_note_opt')),
          ),
          const SizedBox(height: 12),
          TextField(onChanged: (_) => _clearError(), 
            controller: _reason,
            minLines: 2,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: tr('ledger_led_reason_req'),
              hintText: tr('ledger_led_reason_hint_pay'),
            ),
          ),
          FormErrorLine(_error, gap: 8),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _save,
            child: Text(tr('ledger_led_save_reason')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: c.expense),
            onPressed: () =>
                Navigator.pop(context, _LedgerAccountScreenStateDelete.signal),
            icon: const Icon(Icons.delete_outline_rounded),
            label: Text(tr('ledger_led_del_this_payment')),
          ),
        ],
      ),
    );
  }
}

/// The value a form returns to ask for deletion.
class _LedgerAccountScreenStateDelete {
  static const signal = 'delete-entry';
}

/// Read-only details of one bill, with its change history. Returns 'edit' or 'delete' when the owner picks an action.
class _BillDetail extends StatelessWidget {
  const _BillDetail({
    required this.bill,
    required this.info,
    required this.chargesInterest,
  });

  final CreditBill bill;
  final BillBreakdown? info;
  final bool chargesInterest;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final name = bill.billerName.isEmpty ? '-' : bill.billerName;
    final history = bill.edits;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _line(tr('ledger_ent_date'), _billWhen(bill), c),
          _line(tr('ledger_led_cust_or_sup'), name, c),
          _line(
            tr('ledger_led_what_bought'),
            bill.description.isEmpty
                ? '-'
                : creditDescriptionText(bill.description),
            c,
          ),
          _line(tr('ledger_led_bill_amount'), money(bill.finalCents / 100), c),
          if (info != null) ...[
            _line(
              tr('ledger_led_paid_so_far'),
              money(info!.paidCents / 100),
              c,
            ),
            _line(tr('ledger_led_still_owed'), money(info!.openCents / 100), c),
            if (chargesInterest)
              _line(
                tr('ledger_led_int_this_bill'),
                money(info!.interestCents / 100),
                c,
              ),
            _line(tr('ledger_led_days_open'), '${info!.daysOpen}', c),
            _line(
              tr('ledger_led_status'),
              info!.closedOn == null
                  ? tr('ledger_led_open')
                  : trf('ledger_led_cleared_on', {
                      'd': dayLabel(info!.closedOn!),
                    }),
              c,
            ),
          ],
          if (bill.notes.isNotEmpty)
            _line(tr('ledger_led_notes_lbl'), bill.notes, c),
          const SizedBox(height: 12),
          Text(
            history.isEmpty
                ? tr('ledger_led_no_changes')
                : trf('ledger_led_change_hist', {'n': history.length}),
            style: TextStyle(color: c.muted, fontWeight: FontWeight.w700),
          ),
          for (final e in history)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                trf('ledger_led_hist', {
                  'd': dayLabel(e.at),
                  'r': e.reason,
                  'b': e.before,
                  'a': e.after,
                }),
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, 'edit'),
            icon: const Icon(Icons.edit_rounded),
            label: Text(tr('ledger_led_edit_this_bill')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: c.expense),
            onPressed: () => Navigator.pop(context, 'delete'),
            icon: const Icon(Icons.delete_outline_rounded),
            label: Text(tr('ledger_led_del_this_bill')),
          ),
        ],
      ),
    );
  }

  Widget _line(String label, String value, MonovaColors c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(color: c.muted)),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

/// One line that describes a bill, for the activity log and delete prompts.
String _billLabel(CreditBill b) =>
    '${dayLabel(b.date)} · ${b.billerName.isEmpty ? b.description : b.billerName} · ${money(b.finalCents / 100)}';

/// A dialog that asks for a reason of at least 8 letters. Returns the reason, or null when cancelled.
class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.danger = false,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final bool danger;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _reason = TextEditingController();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message, style: TextStyle(color: c.muted, fontSize: 13)),
          const SizedBox(height: 12),
          TextField(onChanged: (_) => _clearError(), 
            controller: _reason,
            minLines: 2,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: tr('ledger_led_reason_req_dlg'),
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('common_cancel')),
        ),
        FilledButton(
          style: widget.danger
              ? FilledButton.styleFrom(backgroundColor: c.expense)
              : null,
          onPressed: () {
            final reason = _reason.text.trim();
            if (reason.length < 8) {
              setState(() => _error = tr('ledger_led_reason_dlg_err'));
              return;
            }
            Navigator.pop(context, reason);
          },
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Deletes a customer with all bills and payments, after a reason is given. The deletion is written to the activity log.
Future<bool> confirmDeleteCustomer(
  BuildContext context,
  CreditAccount account,
) async {
  final reason = await showDialog<String>(
    context: context,
    builder: (ctx) => _ReasonDialog(
      title: tr('ledger_led_del_customer_q'),
      message: trf('ledger_led_del_customer_msg', {
        'name': account.name,
        'bills': account.bills.length,
        'payments': account.payments.length,
      }),
      confirmLabel: tr('common_delete'),
      danger: true,
    ),
  );
  if (reason == null) return false;
  await LedgerActivityStore.add(
    LedgerActivity(
      at: DateTime.now(),
      who: await LedgerActivityStore.whoNow(),
      action: 'deleted',
      kind: 'customer',
      customer: account.name,
      label:
          '${account.bills.length} bills and ${account.payments.length} payments',
      reason: reason,
    ),
  );
  final all = await CreditLedgerStore.load();
  await CreditLedgerStore.save(all.where((a) => a.id != account.id).toList());
  return true;
}
