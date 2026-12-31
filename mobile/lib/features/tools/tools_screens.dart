import 'package:monova_app/core/input_rules.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/bill_store.dart';
import '../../core/groups_store.dart';
import '../../core/profile_store.dart';
import '../../core/finance_calc.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/share_text.dart';
import '../../core/calc_ui.dart';
import '../../core/ui/monova_components.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../state/providers.dart';
import 'bill_balance_card.dart';
import 'contact_picker_sheet.dart';
import '../../core/contacts_picker.dart';
import 'bill_edit_form.dart';
export 'emi_interest_screens.dart';

/// Offline calculators. Open to everyone, signed in or not.
class ToolsScreen extends ConsumerWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.monova;
    final signedIn = ref.watch(sessionProvider).isSignedIn;
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('section_tools'))),
      body: TwoColumnList(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(tr('fin_tools_intro'), style: TextStyle(color: c.muted)),
          const SizedBox(height: 16),
          SectionTitle(tr('fin_tools_sec_money')),
          _ToolTile(
            icon: Icons.account_balance_rounded,
            title: tr('fin_tools_emi_t'),
            subtitle: tr('fin_tools_emi_s'),
            onTap: () => context.push('/tools/emi'),
          ),
          _ToolTile(
            icon: Icons.receipt_long_rounded,
            title: tr('fin_tools_gst_t'),
            subtitle: tr('fin_tools_gst_s'),
            onTap: () => context.push('/tools/gst'),
          ),
          _ToolTile(
            icon: Icons.request_quote_rounded,
            title: tr('fin_tools_tax_t'),
            subtitle: tr('fin_tools_tax_s'),
            onTap: () => context.push('/tools/tax'),
          ),
          _ToolTile(
            icon: Icons.percent_rounded,
            title: tr('fin_tools_interest_t'),
            subtitle: tr('fin_tools_interest_s'),
            onTap: () => context.push('/tools/interest'),
          ),
          _ToolTile(
            icon: Icons.house_rounded,
            title: tr('fin_tools_rent_t'),
            subtitle: tr('fin_tools_rent_s'),
            onTap: () => context.push('/tools/rent'),
          ),
          _ToolTile(
            icon: Icons.currency_exchange_rounded,
            title: tr('fin_tools_currency_t'),
            subtitle: tr('fin_tools_currency_s'),
            onTap: () => context.push('/tools/currency'),
          ),
          SectionTitle(tr('fin_tools_sec_everyday')),
          _ToolTile(
            icon: Icons.calculate_outlined,
            title: tr('fin_tools_calc_t'),
            subtitle: tr('fin_tools_calc_s'),
            onTap: () => context.push('/tools/calculator'),
          ),
          _ToolTile(
            icon: Icons.cake_rounded,
            title: tr('fin_tools_age_t'),
            subtitle: tr('fin_tools_age_s'),
            onTap: () => context.push('/tools/age'),
          ),
          _ToolTile(
            icon: Icons.timer_outlined,
            title: tr('fin_tools_time_t'),
            subtitle: tr('fin_tools_time_s'),
            onTap: () => context.push('/tools/time'),
          ),
          _ToolTile(
            icon: Icons.straighten_rounded,
            title: tr('fin_tools_units_t'),
            subtitle: tr('fin_tools_units_s'),
            onTap: () => context.push('/tools/units'),
          ),
          _ToolTile(
            icon: Icons.calendar_month_rounded,
            title: tr('fin_tools_calendar_t'),
            subtitle: tr('fin_tools_calendar_s'),
            onTap: () => context.push('/tools/calendar'),
          ),
          _ToolTile(
            icon: Icons.access_time_filled_rounded,
            title: tr('fin_tools_clocks_t'),
            subtitle: tr('fin_tools_clocks_s'),
            onTap: () => context.push('/tools/clocks'),
          ),
          SectionTitle(tr('fin_tools_sec_health')),
          _ToolTile(
            icon: Icons.favorite_rounded,
            title: tr('fin_tools_health_t'),
            subtitle: tr('fin_tools_health_s'),
            onTap: () => context.push('/tools/health'),
          ),
          _ToolTile(
            icon: Icons.agriculture_rounded,
            title: tr('fin_tools_farm_t'),
            subtitle: tr('fin_tools_farm_s'),
            onTap: () => context.push('/farm'),
          ),
          const SizedBox(height: 24),
          // The offline build has no accounts, so a sign-in prompt would only promise something that is not in this build.
          if (!signedIn && !ApiConfig.offline)
            SignInGate(
              title: tr('fin_tools_gate_title'),
              message: tr('fin_tools_gate_msg'),
              actionLabel: tr('fin_tools_gate_action'),
            ),
        ],
      ),
    );
  }
}

/// Tool tiles sit in two columns on wide screens and stack on phones. Other children span the full width.
class TwoColumnList extends StatelessWidget {
  const TwoColumnList({
    super.key,
    required this.children,
    this.padding = EdgeInsets.zero,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  static const _wideBreakpoint = 900.0;
  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= _wideBreakpoint;
        // Tiles are paired into rows whose cards stretch to the same height, so neighbours line up.
        final rows = <Widget>[];
        final pending = <Widget>[];

        void flush() {
          if (pending.isEmpty) return;
          // Each tile already has its own bottom spacing, so the row adds none.
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < pending.length; i++) ...[
                    if (i > 0) const SizedBox(width: _gap),
                    Expanded(child: pending[i]),
                  ],
                  if (pending.length == 1) ...[
                    const SizedBox(width: _gap),
                    const Expanded(child: SizedBox.shrink()),
                  ],
                ],
              ),
            ),
          );
          pending.clear();
        }

        for (final child in children) {
          if (wide && child is _ToolTile) {
            pending.add(child);
            if (pending.length == 2) flush();
          } else {
            flush();
            rows.add(child);
          }
        }
        flush();

        return SingleChildScrollView(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          ),
        );
      },
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MonovaCard(
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: c.aurora,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: c.onAccent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: c.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.muted),
          ],
        ),
      ),
    );
  }
}

/// Shown where a feature stores data on the server. Guests see this instead of a dead end.
class SignInGate extends StatelessWidget {
  const SignInGate({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel,
  });

  final String title;
  final String message;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final offline = ApiConfig.offline;
    return MonovaCard(
      gradient: LinearGradient(
        colors: [c.raised, c.border],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            offline ? Icons.offline_bolt_rounded : Icons.lock_outline_rounded,
            color: c.accentStart,
          ),
          const SizedBox(height: 10),
          Text(
            offline ? tr('fin_tools_not_here') : title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 4),
          Text(
            offline ? tr('fin_tools_offline_msg') : message,
            style: TextStyle(color: c.muted, fontSize: 13),
          ),
          if (!offline) ...[
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => context.push('/auth'),
              child: Text(actionLabel ?? tr('sign_in')),
            ),
          ],
        ],
      ),
    );
  }
}

/// Wraps any screen that stores data on the server. Signed-in users see the screen; guests see a sign-in prompt.
class RequiresAccount extends ConsumerWidget {
  const RequiresAccount({
    super.key,
    required this.title,
    required this.child,
    this.message,
  });

  final String title;
  final Widget child;
  final String? message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(sessionProvider).isSignedIn) return child;
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SignInGate(
            title: trf('fin_tools_signin_to', {'title': title}),
            message: message ?? tr('fin_tools_gate_default'),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () => context.push('/tools'),
            icon: const Icon(Icons.calculate_rounded),
            label: Text(tr('fin_tools_open_free')),
          ),
        ],
      ),
    );
  }
}

/// Splits one bill between people on this device. Nothing is stored; use a group after signing in to keep history.
class SplitCalculatorScreen extends StatefulWidget {
  const SplitCalculatorScreen({super.key, this.initialParams});
  final Map<String, dynamic>? initialParams;

  @override
  State<SplitCalculatorScreen> createState() => _SplitCalculatorScreenState();
}

class _SplitCalculatorScreenState extends State<SplitCalculatorScreen> {
  final _total = TextEditingController();
  final List<TextEditingController> _names = [
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];
  final List<TextEditingController> _values = [
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];
  final List<bool> _included = [true, true, true];

  /// Null until the user picks who paid, so the field starts empty instead of showing a made-up name.
  int? _payer;
  String _mode = 'equal';
  String? _error;
  List<String> _lines = [];
  List<({int index, int cents})> _shares = [];

  /// The last calculated bill, waiting to be saved. Null until a calculation succeeds.
  final _billTitle = TextEditingController();
  final _billNotes = TextEditingController();
  List<LocalGroup> _groups = [];
  SavedBill? _pending;

  /// The group the bill being saved belongs to; empty for no group.
  String _billGroupId = '';

  /// Total spent on all saved split bills.
  int get _splitTotal => _saved.fold<int>(0, (sum, b) => sum + b.totalCents);

  int _groupSplitTotal(String groupId) => _saved
      .where((b) => b.groupId == groupId)
      .fold<int>(0, (sum, b) => sum + b.totalCents);
  List<SavedBill> _saved = [];
  bool _savedLoaded = false;

  @override
  void didUpdateWidget(covariant SplitCalculatorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialParams != oldWidget.initialParams &&
        widget.initialParams != null) {
      _applyInitialParams(widget.initialParams);
    }
  }

  void _applyInitialParams(Map<String, dynamic>? params) {
    if (params == null || params.isEmpty) return;
    final title = '${params['title'] ?? ''}'.trim();
    if (title.isNotEmpty) _billTitle.text = title;

    final peopleCount = params['people'] is num
        ? (params['people'] as num).toInt()
        : int.tryParse('${params['people'] ?? ''}');
    if (peopleCount != null && peopleCount >= 2) {
      while (_names.length < peopleCount) {
        _names.add(TextEditingController());
        _values.add(TextEditingController());
        _included.add(true);
      }
      for (var i = 0; i < _names.length; i++) {
        _included[i] = i < peopleCount;
      }
    }

    final rawAmount = params['amount'] is num
        ? (params['amount'] as num).toDouble()
        : double.tryParse('${params['amount'] ?? ''}');
    if (rawAmount != null && rawAmount > 0) {
      final tipPercent = params['tipPercent'] is num
          ? (params['tipPercent'] as num).toDouble()
          : (double.tryParse('${params['tipPercent'] ?? ''}') ?? 0);
      final total = tipPercent > 0
          ? rawAmount * (1 + tipPercent / 100)
          : rawAmount;
      _total.text = total == total.roundToDouble()
          ? total.toInt().toString()
          : total.toStringAsFixed(2);
      _mode = 'equal';
      _payer ??= 0;
      _calculate();
    }
  }

  @override
  void initState() {
    super.initState();
    _applyInitialParams(widget.initialParams);
    loadProfile().then((p) {
      if (p != null && mounted && _names.first.text.trim().isEmpty) {
        _names.first.text = p.name;
      }
    });
    _loadGroups();
    BillStore.load()
        .then((bills) {
          if (!mounted) return;
          setState(() {
            _saved = bills;
            _savedLoaded = true;
          });
        })
        .catchError((Object e) {
          debugPrint('Bill load failed: $e');
          if (mounted) setState(() => _savedLoaded = true);
        });
  }

  Future<void> _savePending() async {
    final bill = _pending;
    if (bill == null) return;
    final toSave = bill.copyWith(
      title: _billTitle.text.trim(),
      notes: _billNotes.text.trim(),
      groupId: _billGroupId,
    );
    final updated = [toSave, ..._saved];
    setState(() {
      _saved = updated;
      _pending = null;
    });
    await BillStore.save(updated);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('fin_tools_bill_saved'))));
    }
  }

  Future<void> _fromContacts() async {
    final List<PickedContact> contacts;
    try {
      contacts = await loadContacts();
    } on ContactsException catch (e) {
      setState(() => _error = e.message);
      return;
    } catch (_) {
      setState(() => _error = tr('fin_tools_contacts_err'));
      return;
    }
    if (!mounted) return;
    final picked = await FormSheet.show<List<PickedContact>>(
      context,
      title: tr('fin_tools_pick_contacts'),
      child: ContactPickerSheet(contacts: contacts),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    setState(() {
      for (final p in picked) {
        final empty = _names.indexWhere((n) => n.text.trim().isEmpty);
        if (empty >= 0) {
          _names[empty].text = p.name;
          _included[empty] = true;
        } else {
          _names.add(TextEditingController(text: p.name));
          _values.add(TextEditingController());
          _included.add(true);
        }
      }
      _error = null;
    });
  }

  /// Names used before (in earlier splits and groups) that are not in this bill yet, so they can be tapped instead of typed.
  List<String> get _suggestions {
    final names = <String>{};
    for (final b in _saved) {
      names.addAll(b.people);
    }
    for (final g in _groups) {
      names.addAll(g.members.map((m) => m.name));
    }
    final current = _names.map((c) => c.text.trim()).toSet();
    return (names
        .where((n) => n.trim().isNotEmpty && !current.contains(n.trim()))
        .toList()
      ..sort());
  }

  /// Puts a suggested name into the first empty person box, or adds a new person.
  void _addKnownName(String name) {
    setState(() {
      final empty = _names.indexWhere((n) => n.text.trim().isEmpty);
      if (empty >= 0) {
        _names[empty].text = name;
        _included[empty] = true;
      } else {
        _names.add(TextEditingController(text: name));
        _values.add(TextEditingController());
        _included.add(true);
      }
    });
  }

  /// Reads the saved groups. A group chosen for this bill that no longer exists is cleared.
  Future<void> _loadGroups() async {
    final groups = await GroupStore.load();
    if (!mounted) return;
    setState(() {
      _groups = groups;
      if (_billGroupId.isNotEmpty && !groups.any((g) => g.id == _billGroupId)) {
        _billGroupId = '';
      }
    });
  }

  /// The one group choice for this bill: it is saved with the bill, and its people are loaded when a group is picked.
  void _chooseGroup(String id) {
    setState(() => _billGroupId = id);
    if (id.isNotEmpty) _useGroup(id);
  }

  /// Opens the group screen to create a group, then reloads the list so the new group can be picked here.
  Future<void> _createGroup() async {
    await context.push('/groups');
    await _loadGroups();
  }

  /// Fills the people from a saved group, so the bill can be split among the same people.
  void _useGroup(String id) {
    final matches = _groups.where((g) => g.id == id).toList();
    if (matches.isEmpty) return;
    final members = matches.first.members;
    setState(() {
      while (_names.length < members.length) {
        _names.add(TextEditingController());
        _values.add(TextEditingController());
        _included.add(true);
      }
      for (var i = 0; i < _names.length; i++) {
        if (i < members.length) {
          _names[i].text = members[i].name;
          _included[i] = true;
        } else {
          _names[i].text = '';
          _included[i] = false;
        }
      }
      _payer = null;
      _pending = null;
      _lines = [];
      _shares = [];
    });
  }

  Future<void> _shareBill(SavedBill bill) async {
    final lines = <String>[
      bill.title.isEmpty ? tr('fin_tools_bill_split') : bill.title,
      trf('fin_tools_total_paid_by', {
        'amount': money(bill.totalCents / 100),
        'payer': bill.payer,
      }),
      trf('fin_tools_shared_by', {'people': bill.people.join(', ')}),
      if (bill.notes.isNotEmpty)
        trf('fin_tools_notes_line', {'notes': bill.notes}),
      bill.settlements.isEmpty
          ? tr('fin_tools_all_settled')
          : '${tr('fin_tools_who_pays')}:',
      for (final s in bill.settlements)
        trf('fin_tools_pays_line', {
          'from': s.from,
          'to': s.to,
          'amount': money(s.cents / 100),
        }),
    ];
    await shareText(lines.join('\n'), subject: lines.first);
  }

  /// Opens the saved bill for changes; the changed bill replaces the old one and the balances update.
  Future<void> _editBill(SavedBill bill) async {
    final changed = await editSavedBill(context, bill);
    if (changed == null) return;
    final updated = [for (final b in _saved) b.id == bill.id ? changed : b];
    setState(() => _saved = updated);
    await BillStore.save(updated);
  }

  Future<void> _deleteBill(String id) async {
    if (!await confirmAction(context, title: tr('del_item_q'), body: tr('plans_delete_body'), action: tr('common_delete'))) return;
    final updated = _saved.where((b) => b.id != id).toList();
    setState(() => _saved = updated);
    await BillStore.save(updated);
  }

  @override
  void dispose() {
    _total.dispose();
    _billTitle.dispose();
    _billNotes.dispose();
    for (final c in [..._names, ..._values]) {
      c.dispose();
    }
    super.dispose();
  }

  void _addPerson() {
    setState(() {
      _names.add(TextEditingController());
      _values.add(TextEditingController());
      _included.add(true);
    });
  }

  /// Removes a person. At least two people must remain to split a bill.
  void _removePerson(int i) {
    if (_names.length <= 2) return;
    setState(() {
      _names.removeAt(i).dispose();
      _values.removeAt(i).dispose();
      _included.removeAt(i);
      if (_payer == i) {
        _payer = null;
      } else if (_payer != null && _payer! > i) {
        _payer = _payer! - 1;
      }
    });
  }

  void _calculate() {
    try {
      final total = double.parse(_total.text.replaceAll(',', ''));
      final totalCents = (total * 100).round();
      final idx = [
        for (var i = 0; i < _names.length; i++)
          if (_included[i]) i,
      ];
      if (idx.length < 2) throw ArgumentError(tr('fin_tools_err_two'));
      final values = [
        for (final i in idx)
          _mode == 'equal' ? null : double.tryParse(_values[i].text.trim()),
      ];
      final cents = FinanceCalc.splitCents(
        totalCents: totalCents,
        mode: _mode,
        values: values,
      );

      final shares = [
        for (var k = 0; k < idx.length; k++) (index: idx[k], cents: cents[k]),
      ];
      final net = <String, int>{};
      for (final s in shares) {
        net[s.index.toString()] = (net[s.index.toString()] ?? 0) - s.cents;
      }
      final payer = _payer;
      if (payer == null) throw ArgumentError(tr('fin_tools_err_payer'));
      net[payer.toString()] = (net[payer.toString()] ?? 0) + totalCents;
      final payments = FinanceCalc.settle(net);

      String nameOf(String key) {
        final i = int.parse(key);
        final n = _names[i].text.trim();
        return n.isEmpty ? trf('fin_tools_person_n', {'number': i + 1}) : n;
      }

      final now = DateTime.now();
      setState(() {
        _error = null;
        _shares = shares;
        _pending = SavedBill(
          id: now.microsecondsSinceEpoch.toString(),
          title: _billTitle.text.trim(),
          notes: _billNotes.text.trim(),
          createdAt: now,
          totalCents: totalCents,
          payer: nameOf(payer.toString()),
          people: [for (final s in shares) nameOf(s.index.toString())],
          settlements: [
            for (final p in payments)
              Settlement(
                from: nameOf(p.from),
                to: nameOf(p.to),
                cents: p.cents,
              ),
          ],
        );
        _lines = payments.isEmpty
            ? [tr('fin_tools_all_settled')]
            : [
                for (final p in payments)
                  trf('fin_tools_pays_line', {
                    'from': nameOf(p.from),
                    'to': nameOf(p.to),
                    'amount': money(p.cents / 100),
                  }),
              ];
      });
    } catch (e) {
      setState(() {
        _error = e is ArgumentError
            ? (e.message as String? ?? tr('fin_tools_err_amounts'))
            : tr('fin_tools_err_amounts');
        _lines = [];
        _shares = [];
        _pending = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return CalcPage(
      title: tr('fin_tools_split_t'),
      children: [
        // One column: full width on a phone, capped at 560 on wide screens.
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // One group choice: it sets the people (if picked here) and is saved with the bill.
                _section(
                  c,
                  tr('nav_groups'),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        isDense: false,
                        itemHeight: null,
                        key: const ValueKey('group-picker'),
                        initialValue: _billGroupId,
                        isExpanded: true,
                        menuMaxHeight: 260,
                        decoration: InputDecoration(
                          label: MonovaFieldLabel(tr('fin_tools_add_to_group')),
                          helperText: tr('fin_tools_load_group'),
                          isDense: true,
                        ),
                        items: [
                          DropdownMenuItem(
                            value: '',
                            child: Text(tr('fin_tools_no_group')),
                          ),
                          for (final g in _groups)
                            DropdownMenuItem(value: g.id, child: Text(g.name)),
                        ],
                        onChanged: (id) => _chooseGroup(id ?? ''),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        key: const ValueKey('create-group'),
                        onPressed: _createGroup,
                        icon: const Icon(Icons.group_add_rounded, size: 18),
                        label: Text(tr('grp_create_a_group')),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                        ),
                      ),
                    ],
                  ),
                ),
                _section(
                  c,
                  tr('fin_tools_the_bill'),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        tr('fin_tools_bill_total'),
                        style: TextStyle(color: c.muted, fontSize: 13),
                      ),
                      TextField(
                        controller: _total,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: c.ink,
                        ),
                        decoration: InputDecoration(
                          prefixText: '₹ ',
                          prefixStyle: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            color: c.ink,
                          ),
                          hintText: '0',
                          border: InputBorder.none,
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      Divider(height: 20, color: c.border),
                      TextField(
                        controller: _billTitle,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: tr('fin_tools_what_for'),
                          hintMaxLines: 4,
                          hintText: tr('fin_tools_what_for_hint'),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _billNotes,
                        minLines: 1,
                        maxLines: 3,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: tr('fin_tools_notes_opt'),
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
                ),
                _section(c, tr('fin_tools_paid_by'), _paidByChips(c)),
                _section(
                  c,
                  tr('fin_tools_split'),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      MonovaSegmentedTabs<String>(
                        segments: [
                          ('equal', tr('fin_tools_mode_equal')),
                          ('exact', tr('fin_tools_mode_exact')),
                          ('percent', tr('fin_tools_mode_percent')),
                          ('shares', tr('fin_tools_mode_shares')),
                        ],
                        selected: _mode,
                        onChanged: (v) => setState(() => _mode = v),
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < _names.length; i++) ...[
                        if (i > 0) Divider(height: 1, color: c.border),
                        _personRow(c, i),
                      ],
                      if (_suggestions.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final n in _suggestions)
                              ActionChip(
                                label: Text(n),
                                avatar: const Icon(
                                  Icons.person_outline_rounded,
                                  size: 16,
                                ),
                                onPressed: () => _addKnownName(n),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _addPerson,
                              icon: const Icon(
                                Icons.person_add_alt_1_rounded,
                                size: 18,
                              ),
                              label: Text(tr('fin_tools_add_person')),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(44),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _fromContacts,
                              icon: const Icon(
                                Icons.contacts_rounded,
                                size: 18,
                              ),
                              label: Text(tr('fin_tools_contacts')),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(44),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 12),
                  child: Text(
                    _summaryLine(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: c.muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (_mismatch != null) _redText(c, _mismatch!),
                if (_error != null) _redText(c, _error!),
                if (_mismatch != null || _error != null)
                  const SizedBox(height: 10),
                CalcButton(label: tr('fin_tools_calculate'), onTap: _calculate),
                if (_shares.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  CalcCard(
                    title: tr('fin_tools_each_pays'),
                    child: Column(
                      children: [
                        for (final s in _shares)
                          _kv(c, _displayName(s.index), money(s.cents / 100)),
                      ],
                    ),
                  ),
                  CalcCard(
                    title: tr('fin_tools_who_pays'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final l in _lines)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              l,
                              style: TextStyle(color: c.ink, fontSize: 15),
                            ),
                          ),
                      ],
                    ),
                  ),
                  CalcButton(
                    label: tr('fin_tools_save_bill'),
                    outlined: true,
                    onTap: _pending == null ? null : _savePending,
                  ),
                ],
                const SizedBox(height: 12),
                const BillBalanceCard(),
                if (_savedLoaded && _saved.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  CalcHeroTile(
                    label: tr('fin_tools_total_split'),
                    value: money(_splitTotal / 100),
                  ),
                  const SizedBox(height: 12),
                  CalcStatGrid(
                    items: [
                      for (final g in _groups)
                        if (_groupSplitTotal(g.id) > 0)
                          (g.name, money(_groupSplitTotal(g.id) / 100)),
                      if (_saved.any((b) => b.groupId.isEmpty))
                        (
                          tr('fin_tools_no_group'),
                          money(
                            _saved
                                    .where((b) => b.groupId.isEmpty)
                                    .fold<int>(
                                      0,
                                      (sum, b) => sum + b.totalCents,
                                    ) /
                                100,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    tr('fin_tools_saved_bills'),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: c.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final bill in _saved) _savedBillCard(c, bill),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// A titled card used for each part of the split form.
  Widget _section(MonovaColors c, String title, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: MonovaCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    ),
  );

  /// One choice chip per person in the bill. The payer is one of these people.
  Widget _paidByChips(MonovaColors c) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (var i = 0; i < _names.length; i++)
        ChoiceChip(
          label: Text(_displayName(i)),
          selected: _payer == i,
          showCheckmark: false,
          selectedColor: c.accentStart.withValues(alpha: 0.18),
          side: BorderSide(color: _payer == i ? c.accentStart : c.border),
          labelStyle: TextStyle(color: c.ink, fontWeight: FontWeight.w600),
          onSelected: (_) => setState(() => _payer = i),
        ),
    ],
  );

  Widget _redText(MonovaColors c, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(color: c.expense, fontWeight: FontWeight.w600),
    ),
  );

  String _displayName(int i) => _names[i].text.trim().isEmpty
      ? trf('fin_tools_person_n', {'number': i + 1})
      : _names[i].text.trim();

  Widget _kv(MonovaColors c, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(color: c.muted, fontSize: 15)),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: c.ink,
          ),
        ),
      ],
    ),
  );

  /// The bill total typed above, in rupees. Commas are ignored, as in _calculate.
  double get _totalPreviewRupees =>
      double.tryParse(_total.text.replaceAll(',', '').trim()) ?? 0;

  /// Equal-mode share in paise for each included person. Uses the same split as Calculate, so the numbers shown
  /// on the rows add up to the bill and match what is saved.
  Map<int, int> get _equalCents {
    final included = [
      for (var i = 0; i < _names.length; i++)
        if (_included[i]) i,
    ];
    final totalCents = (_totalPreviewRupees * 100).round();
    if (included.isEmpty || totalCents <= 0) return {};
    final cents = FinanceCalc.splitCents(
      totalCents: totalCents,
      mode: 'equal',
      values: List<double?>.filled(included.length, null),
    );
    return {for (var k = 0; k < included.length; k++) included[k]: cents[k]};
  }

  /// Line under the people: total, number of people, and each share in equal mode.
  String _summaryLine() {
    final count = _included.where((x) => x).length;
    final shares = _equalCents.values.toList()..sort();
    final each = shares.isEmpty
        ? null
        : shares.first == shares.last
        ? trf('fin_tools_each', {'amount': money(shares.first / 100)})
        : trf('fin_tools_each_range', {
            'from': money(shares.first / 100),
            'to': money(shares.last / 100),
          });
    return [
      trf('fin_tools_total_line', {'amount': money(_totalPreviewRupees)}),
      trf('fin_tools_people_count', {'count': count}),
      if (_mode == 'equal' && each != null) each,
    ].join('  ·  ');
  }

  /// Shown in red above the button when exact amounts or percentages do not add up. Display only; _calculate still decides.
  String? get _mismatch {
    final included = [
      for (var i = 0; i < _names.length; i++)
        if (_included[i]) i,
    ];
    if (_mode == 'exact') {
      final sum = included.fold<double>(
        0,
        (s, i) => s + (double.tryParse(_values[i].text.trim()) ?? 0),
      );
      final total = _totalPreviewRupees;
      if ((sum - total).abs() > 0.005) {
        return trf('fin_tools_mismatch_exact', {
          'sum': money(sum),
          'total': money(total),
        });
      }
    }
    if (_mode == 'percent') {
      final sum = included.fold<double>(
        0,
        (s, i) => s + (double.tryParse(_values[i].text.trim()) ?? 0),
      );
      if ((sum - 100).abs() > 0.005) {
        return trf('fin_tools_mismatch_percent', {
          'sum': sum.toStringAsFixed(sum == sum.roundToDouble() ? 0 : 2),
        });
      }
    }
    return null;
  }

  /// One person: include checkbox, name (takes the free width), the share or the entered value, and remove.
  Widget _personRow(MonovaColors c, int i) => LayoutBuilder(builder: (context, box) {
    final compact = box.maxWidth < MediaQuery.textScalerOf(context).scale(340);
    final identity = Row(children: [
        Checkbox(
          value: _included[i],
          visualDensity: VisualDensity.compact,
          onChanged: (v) => setState(() => _included[i] = v ?? false),
        ),
        Expanded(
          child: TextField(
            controller: _names[i],
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              hintMaxLines: 4, hintText: tr('fin_tools_name_optional'),
              isDense: true,
              border: InputBorder.none,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
    ]);
    final share = Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        SizedBox(
          width: compact ? box.maxWidth - 48 : 110,
          // In equal mode each included person's share is shown on their row, so nobody has to work it out.
          child: _mode == 'equal'
              ? Text(
                  _included[i] ? money((_equalCents[i] ?? 0) / 100) : '—',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: _included[i] ? c.ink : c.muted,
                  ),
                )
              : TextField(
                  controller: _values[i],
                  textAlign: TextAlign.end,
                  textInputAction: TextInputAction.next,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: amountFormatters,
                  decoration: InputDecoration(
                    hintText: _mode == 'percent'
                        ? '0'
                        : (_mode == 'shares' ? '1' : '0'),
                    suffixText: _mode == 'percent' ? '%' : null,
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
        ),
        IconButton(
          tooltip: tr('fin_tools_remove_person'),
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.person_remove_alt_1_rounded, size: 20),
          onPressed: _names.length > 2 ? () => _removePerson(i) : null,
        ),
    ]);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: compact
          ? Column(children: [identity, share])
          : Row(children: [Expanded(child: identity), const SizedBox(width: 8), share]),
    );
  });

  Widget _savedBillCard(MonovaColors c, SavedBill bill) => CalcCard(
    padding: const EdgeInsets.fromLTRB(14, 12, 6, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bill.title.isEmpty ? bill.payer : bill.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: c.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    trf('fin_tools_paid_by_line', {
                      'amount': money(bill.totalCents / 100),
                      'payer': bill.payer,
                    }),
                    style: TextStyle(fontWeight: FontWeight.w700, color: c.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${bill.createdAt.day.toString().padLeft(2, '0')}/${bill.createdAt.month.toString().padLeft(2, '0')}/${bill.createdAt.year} · ${bill.people.join(', ')}',
                    style: TextStyle(color: c.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (bill.notes.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            bill.notes,
            style: TextStyle(
              color: c.muted,
              fontSize: 12,
              fontStyle: FontStyle.italic,
              height: 1.35,
            ),
          ),
        ],
        const SizedBox(height: 6),
        if (bill.settlements.isEmpty)
          Text(
            tr('fin_tools_all_settled'),
            style: TextStyle(color: c.muted, fontSize: 13),
          )
        else
          for (final s in bill.settlements)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                trf('fin_tools_pays_line', {
                  'from': s.from,
                  'to': s.to,
                  'amount': money(s.cents / 100),
                }),
                style: TextStyle(fontSize: 13, color: c.ink),
              ),
            ),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            IconButton(
              tooltip: tr('fin_tools_share_bill'),
              icon: Icon(Icons.share_rounded, color: c.accentStart),
              onPressed: () => _shareBill(bill),
            ),
            IconButton(
              tooltip: tr('fin_tools_edit_bill'),
              icon: Icon(Icons.edit_rounded, color: c.accentStart),
              onPressed: () => _editBill(bill),
            ),
            IconButton(
              tooltip: tr('fin_tools_delete_bill'),
              icon: Icon(Icons.delete_outline_rounded, color: c.expense),
              onPressed: () => _deleteBill(bill.id),
            ),
          ],
        ),
      ],
    ),
  );
}
