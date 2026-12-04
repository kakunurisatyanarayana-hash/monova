import 'package:monova_app/core/input_rules.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/bill_store.dart';
import '../../core/groups_store.dart';
import '../../core/profile_store.dart';
import '../../core/finance_calc.dart';
import '../../core/format.dart';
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
      appBar: AppBar(title: const Text('Tools')),
      body: TwoColumnList(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text('Plan before you commit. These run on your device and need no account.', style: TextStyle(color: c.muted)),
          const SizedBox(height: 16),
          _ToolTile(
            icon: Icons.account_balance_rounded,
            title: 'Loan calculator (India)',
            subtitle: 'EMI, GST on fees, processing and other charges, APR, full schedule. Every loan type compared side by side.',
            onTap: () => context.push('/tools/emi'),
          ),
          _ToolTile(
            icon: Icons.calculate_outlined,
            title: 'Calculator',
            subtitle: 'Basic and scientific calculator with memory, history, degrees and radians.',
            onTap: () => context.push('/tools/calculator'),
          ),
          _ToolTile(
            icon: Icons.cake_rounded,
            title: 'Age calculator',
            subtitle: 'Exact age in years, months and days, next birthday and days to it.',
            onTap: () => context.push('/tools/age'),
          ),
          _ToolTile(
            icon: Icons.timer_outlined,
            title: 'Time calculator',
            subtitle: 'Time between two clocks, a time plus or minus hours and minutes, and time zone conversion.',
            onTap: () => context.push('/tools/time'),
          ),
          _ToolTile(
            icon: Icons.currency_exchange_rounded,
            title: 'Currency converter',
            subtitle: 'Convert any currency. Rates update online once a day; type your own to override. Works offline with saved rates.',
            onTap: () => context.push('/tools/currency'),
          ),
          _ToolTile(
            icon: Icons.straighten_rounded,
            title: 'Unit converter',
            subtitle: 'Length, area and land (acre, gunta, cent, ground, chain, link), weight, volume, speed and temperature. Every unit at once.',
            onTap: () => context.push('/tools/units'),
          ),
          _ToolTile(
            icon: Icons.access_time_filled_rounded,
            title: 'World clocks',
            subtitle: 'Up to five live clocks for any cities, with daylight saving. Like IST, EST and PST side by side.',
            onTap: () => context.push('/tools/clocks'),
          ),
          _ToolTile(
            icon: Icons.agriculture_rounded,
            title: 'Farm and labour',
            subtitle: 'Crop lots with tharam deduction, workers, daily attendance, wages and closing jobs. Stays on this phone.',
            onTap: () => context.push('/farm'),
          ),
          _ToolTile(
            icon: Icons.favorite_rounded,
            title: 'BMI and health check',
            subtitle: 'BMI, healthy weight range, body measures, an energy check, and a personal summary. Stays on this phone.',
            onTap: () => context.push('/tools/health'),
          ),
          _ToolTile(
            icon: Icons.house_rounded,
            title: 'Rent calculator',
            subtitle: 'Total rent over a lease with a yearly increase, lease end date and deposit.',
            onTap: () => context.push('/tools/rent'),
          ),
          _ToolTile(
            icon: Icons.receipt_long_rounded,
            title: 'GST calculator',
            subtitle: 'Add GST to a price or remove it from a GST-inclusive price, with CGST and SGST split.',
            onTap: () => context.push('/tools/gst'),
          ),
          _ToolTile(
            icon: Icons.request_quote_rounded,
            title: 'Income tax (India)',
            subtitle: 'Tax under the new and old regimes side by side, with deductions, rebate, surcharge and cess.',
            onTap: () => context.push('/tools/tax'),
          ),
          _ToolTile(
            icon: Icons.percent_rounded,
            title: 'Interest calculator',
            subtitle: 'Simple and compound interest, growth of savings or the cost of a debt.',
            onTap: () => context.push('/tools/interest'),
          ),
          _ToolTile(
            icon: Icons.lock_rounded,
            title: 'Passwords and notes',
            subtitle: 'Keep logins, PINs and any note you want to remember. Stored on this device only.',
            onTap: () => context.push('/vault'),
          ),
          _ToolTile(
            icon: Icons.menu_book_rounded,
            title: 'Customers',
            subtitle: 'Bills given on credit, payments, and interest worked out for each day. Final amount on any date.',
            onTap: () => context.push('/ledger'),
          ),
          _ToolTile(
            icon: Icons.credit_card_rounded,
            title: 'Saved cards',
            subtitle: 'Card name, bank, last four digits, expiry and a photo of the card. Stored on this device.',
            onTap: () => context.push('/saved-cards'),
          ),
          _ToolTile(
            icon: Icons.backup_rounded,
            title: 'Backup and restore',
            subtitle: 'Encrypted text backup of passwords, notes and calculator data. Restore it on a second device.',
            onTap: () => context.push('/backup'),
          ),
          _ToolTile(
            icon: Icons.call_split_rounded,
            title: 'Split a bill',
            subtitle: 'Split a bill equally, by exact amounts, percentages or shares, and see who pays whom.',
            onTap: () => context.push('/tools/split'),
          ),
          const SizedBox(height: 24),
          // The offline build has no accounts, so a sign-in prompt would only promise something that is not in this build.
          if (!signedIn && !ApiConfig.offline)
            SignInGate(
              title: 'Want your money in one place?',
              message: 'Sign in to save accounts, cards, groups and budgets, and to see your dashboard and insights.',
              actionLabel: 'Sign in or create account',
            ),
        ],
      ),
    );
  }
}

/// Tool tiles sit in two columns on wide screens and stack on phones. Other children span the full width.
class TwoColumnList extends StatelessWidget {
  const TwoColumnList({super.key, required this.children, this.padding = EdgeInsets.zero});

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
          rows.add(IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < pending.length; i++) ...[
                  if (i > 0) const SizedBox(width: _gap),
                  Expanded(child: pending[i]),
                ],
                if (pending.length == 1) ...[const SizedBox(width: _gap), const Expanded(child: SizedBox.shrink())],
              ],
            ),
          ));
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
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
        );
      },
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({required this.icon, required this.title, required this.subtitle, required this.onTap});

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
              decoration: BoxDecoration(gradient: c.aurora, borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: c.onAccent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: c.muted, fontSize: 12)),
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
  const SignInGate({super.key, required this.title, required this.message, this.actionLabel = 'Sign in'});

  final String title;
  final String message;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final offline = ApiConfig.offline;
    return MonovaCard(
      gradient: LinearGradient(colors: [c.raised, c.border], begin: Alignment.topLeft, end: Alignment.bottomRight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(offline ? Icons.offline_bolt_rounded : Icons.lock_outline_rounded, color: c.accentStart),
          const SizedBox(height: 10),
          Text(offline ? 'Not in this version' : title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 4),
          Text(
            offline ? 'Accounts, sync and saved records arrive in the full MONOVA release. Every tool here works without an account.' : message,
            style: TextStyle(color: c.muted, fontSize: 13),
          ),
          if (!offline) ...[
            const SizedBox(height: 14),
            FilledButton(onPressed: () => context.push('/auth'), child: Text(actionLabel)),
          ],
        ],
      ),
    );
  }
}

/// Wraps any screen that stores data on the server. Signed-in users see the screen; guests see a sign-in prompt.
class RequiresAccount extends ConsumerWidget {
  const RequiresAccount({super.key, required this.title, required this.child, this.message});

  final String title;
  final Widget child;
  final String? message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(sessionProvider).isSignedIn) return child;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SignInGate(
            title: 'Sign in to use $title',
            message: message ?? 'This keeps your data safe on the server and in sync. Tools stay free to use without an account.',
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () => context.push('/tools'),
            icon: const Icon(Icons.calculate_rounded),
            label: const Text('Open free tools instead'),
          ),
        ],
      ),
    );
  }
}



/// Splits one bill between people on this device. Nothing is stored; use a group after signing in to keep history.
class SplitCalculatorScreen extends StatefulWidget {
  const SplitCalculatorScreen({super.key});

  @override
  State<SplitCalculatorScreen> createState() => _SplitCalculatorScreenState();
}

class _SplitCalculatorScreenState extends State<SplitCalculatorScreen> {
  final _total = TextEditingController();
  final List<TextEditingController> _names = [TextEditingController(), TextEditingController(), TextEditingController()];
  final List<TextEditingController> _values = [TextEditingController(), TextEditingController(), TextEditingController()];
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

  int _groupSplitTotal(String groupId) => _saved.where((b) => b.groupId == groupId).fold<int>(0, (sum, b) => sum + b.totalCents);
  List<SavedBill> _saved = [];
  bool _savedLoaded = false;

  @override
  void initState() {
    super.initState();
    loadProfile().then((p) {
      if (p != null && mounted && _names.first.text.trim().isEmpty) _names.first.text = p.name;
    });
    GroupStore.load().then((groups) {
      if (mounted) setState(() => _groups = groups);
    });
    BillStore.load().then((bills) {
      if (!mounted) return;
      setState(() {
        _saved = bills;
        _savedLoaded = true;
      });
    }).catchError((Object e) {
      debugPrint('Bill load failed: $e');
      if (mounted) setState(() => _savedLoaded = true);
    });
  }

  Future<void> _savePending() async {
    final bill = _pending;
    if (bill == null) return;
    final toSave = bill.copyWith(title: _billTitle.text.trim(), notes: _billNotes.text.trim(), groupId: _billGroupId);
    final updated = [toSave, ..._saved];
    setState(() {
      _saved = updated;
      _pending = null;
    });
    await BillStore.save(updated);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bill saved. Balances on the dashboard are updated.')));
  }

  Future<void> _fromContacts() async {
    final List<PickedContact> contacts;
    try {
      contacts = await loadContacts();
    } on ContactsException catch (e) {
      setState(() => _error = e.message);
      return;
    } catch (_) {
      setState(() => _error = 'Contacts could not be opened. Please try again.');
      return;
    }
    if (!mounted) return;
    final picked = await FormSheet.show<List<PickedContact>>(
      context,
      title: 'Pick people from contacts',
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
    return (names.where((n) => n.trim().isNotEmpty && !current.contains(n.trim())).toList()..sort());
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
      bill.title.isEmpty ? 'Bill split' : bill.title,
      'Total ${money(bill.totalCents / 100)}, paid by ${bill.payer}',
      'Shared by: ${bill.people.join(', ')}',
      if (bill.notes.isNotEmpty) 'Notes: ${bill.notes}',
      bill.settlements.isEmpty ? 'Everyone is settled.' : 'Who pays whom:',
      for (final s in bill.settlements) '${s.from} pays ${s.to} ${money(s.cents / 100)}',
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
      final idx = [for (var i = 0; i < _names.length; i++) if (_included[i]) i];
      if (idx.length < 2) throw ArgumentError('Pick at least two people to split with.');
      final values = [for (final i in idx) _mode == 'equal' ? null : double.tryParse(_values[i].text.trim())];
      final cents = FinanceCalc.splitCents(totalCents: totalCents, mode: _mode, values: values);

      final shares = [for (var k = 0; k < idx.length; k++) (index: idx[k], cents: cents[k])];
      final net = <String, int>{};
      for (final s in shares) {
        net[s.index.toString()] = (net[s.index.toString()] ?? 0) - s.cents;
      }
      final payer = _payer;
      if (payer == null) throw ArgumentError('Choose who paid the bill.');
      net[payer.toString()] = (net[payer.toString()] ?? 0) + totalCents;
      final payments = FinanceCalc.settle(net);

      String nameOf(String key) {
        final i = int.parse(key);
        final n = _names[i].text.trim();
        return n.isEmpty ? 'Person ${i + 1}' : n;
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
            for (final p in payments) Settlement(from: nameOf(p.from), to: nameOf(p.to), cents: p.cents),
          ],
        );
        _lines = payments.isEmpty
            ? ['Everyone is settled.']
            : [for (final p in payments) '${nameOf(p.from)} pays ${nameOf(p.to)} ${money(p.cents / 100)}'];
      });
    } catch (e) {
      setState(() {
        _error = e is ArgumentError ? (e.message as String? ?? 'Check the amounts.') : 'Check the amounts.';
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
      title: 'Split a bill',
      children: [
        // One column: full width on a phone, capped at 560 on wide screens.
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_groups.isNotEmpty)
                  _section(
                    c,
                    'Start from a group',
                    DropdownButtonFormField<String>(
                      key: const ValueKey('group-picker'),
                      hint: const Text('Choose a group'),
                      isExpanded: true,
                      menuMaxHeight: 260,
                      decoration: const InputDecoration(labelText: 'Load the people from a group', isDense: true),
                      items: [for (final g in _groups) DropdownMenuItem(value: g.id, child: Text(g.name))],
                      onChanged: (id) {
                        if (id != null) _useGroup(id);
                      },
                    ),
                  ),
                _section(
                  c,
                  'The bill',
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Bill total', style: TextStyle(color: c.muted, fontSize: 13)),
                      TextField(
                        controller: _total,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: c.ink),
                        decoration: InputDecoration(
                          prefixText: '₹ ',
                          prefixStyle: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: c.ink),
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
                        decoration: const InputDecoration(labelText: 'What was it for?', hintText: 'Dinner, petrol, flat rent', isDense: true),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _billNotes,
                        minLines: 1,
                        maxLines: 3,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(labelText: 'Notes (optional)', isDense: true),
                      ),
                    ],
                  ),
                ),
                _section(c, 'Paid by', _paidByChips(c)),
                _section(
                  c,
                  'Split',
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      MonovaSegmentedTabs<String>(
                        segments: const [('equal', 'Equal'), ('exact', 'Exact'), ('percent', 'Percent'), ('shares', 'Shares')],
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
                              ActionChip(label: Text(n), avatar: const Icon(Icons.person_outline_rounded, size: 16), onPressed: () => _addKnownName(n)),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _addPerson,
                              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                              label: const Text('Add person'),
                              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _fromContacts,
                              icon: const Icon(Icons.contacts_rounded, size: 18),
                              label: const Text('Contacts'),
                              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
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
                    style: TextStyle(color: c.muted, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                if (_mismatch != null) _redText(c, _mismatch!),
                if (_error != null) _redText(c, _error!),
                if (_mismatch != null || _error != null) const SizedBox(height: 10),
                CalcButton(label: 'Calculate', onTap: _calculate),
                if (_shares.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  CalcCard(
                    title: 'Each person pays',
                    child: Column(
                      children: [
                        for (final s in _shares) _kv(c, _displayName(s.index), money(s.cents / 100)),
                      ],
                    ),
                  ),
                  CalcCard(
                    title: 'Who pays whom',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final l in _lines)
                          Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(l, style: TextStyle(color: c.ink, fontSize: 15))),
                      ],
                    ),
                  ),
                  if (_groups.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: DropdownButtonFormField<String>(
                        key: const ValueKey('bill-group'),
                        initialValue: _billGroupId,
                        menuMaxHeight: 260,
                        decoration: const InputDecoration(labelText: 'Add this bill to a group', isDense: true),
                        items: [
                          const DropdownMenuItem(value: '', child: Text('No group')),
                          for (final g in _groups) DropdownMenuItem(value: g.id, child: Text(g.name)),
                        ],
                        onChanged: (v) => setState(() => _billGroupId = v ?? ''),
                      ),
                    ),
                  CalcButton(label: 'Save this bill', outlined: true, onTap: _pending == null ? null : _savePending),
                ],
                const SizedBox(height: 12),
                const BillBalanceCard(),
                if (_savedLoaded && _saved.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  CalcHeroTile(label: 'Total spent on split bills', value: money(_splitTotal / 100)),
                  const SizedBox(height: 12),
                  CalcStatGrid(items: [
                    for (final g in _groups)
                      if (_groupSplitTotal(g.id) > 0) (g.name, money(_groupSplitTotal(g.id) / 100)),
                    if (_saved.any((b) => b.groupId.isEmpty))
                      ('No group', money(_saved.where((b) => b.groupId.isEmpty).fold<int>(0, (sum, b) => sum + b.totalCents) / 100)),
                  ]),
                  const SizedBox(height: 16),
                  Text('Saved bills', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: c.ink)),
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
              Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: c.ink)),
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
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: c.expense, fontWeight: FontWeight.w600)),
      );

  String _displayName(int i) => _names[i].text.trim().isEmpty ? 'Person ${i + 1}' : _names[i].text.trim();

  Widget _kv(MonovaColors c, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(child: Text(label, style: TextStyle(color: c.muted, fontSize: 15))),
            Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: c.ink)),
          ],
        ),
      );

  /// The bill total typed above, in rupees. Commas are ignored, as in _calculate.
  double get _totalPreviewRupees => double.tryParse(_total.text.replaceAll(',', '').trim()) ?? 0;

  /// The equal share per included person, in rupees, from the bill total typed above.
  double get _equalShareRupees {
    final count = _included.where((x) => x).length;
    return count == 0 ? 0 : _totalPreviewRupees / count;
  }

  /// Line under the people: total, number of people, and each share in equal mode.
  String _summaryLine() {
    final count = _included.where((x) => x).length;
    return [
      'Total ${money(_totalPreviewRupees)}',
      '$count ${count == 1 ? 'person' : 'people'}',
      if (_mode == 'equal' && count > 0) '${money(_equalShareRupees)} each',
    ].join('  ·  ');
  }

  /// Shown in red above the button when exact amounts or percentages do not add up. Display only; _calculate still decides.
  String? get _mismatch {
    final included = [for (var i = 0; i < _names.length; i++) if (_included[i]) i];
    if (_mode == 'exact') {
      final sum = included.fold<double>(0, (s, i) => s + (double.tryParse(_values[i].text.trim()) ?? 0));
      final total = _totalPreviewRupees;
      if ((sum - total).abs() > 0.005) return 'Exact amounts add up to ${money(sum)}, but the bill is ${money(total)}.';
    }
    if (_mode == 'percent') {
      final sum = included.fold<double>(0, (s, i) => s + (double.tryParse(_values[i].text.trim()) ?? 0));
      if ((sum - 100).abs() > 0.005) return 'Percentages add up to ${sum.toStringAsFixed(sum == sum.roundToDouble() ? 0 : 2)}%, not 100%.';
    }
    return null;
  }

  /// One person: include checkbox, name (takes the free width), the share or the entered value, and remove.
  Widget _personRow(MonovaColors c, int i) => SizedBox(
        height: 60,
        child: Row(
          children: [
            Checkbox(
              value: _included[i],
              visualDensity: VisualDensity.compact,
              onChanged: (v) => setState(() => _included[i] = v ?? false),
            ),
            Expanded(
              child: TextField(
                controller: _names[i],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(hintText: 'Person ${i + 1}', isDense: true, border: InputBorder.none),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 96,
              // In equal mode each included person's share is shown on their row, so nobody has to work it out.
              child: _mode == 'equal'
                  ? Text(
                      _included[i] ? money(_equalShareRupees) : '—',
                      textAlign: TextAlign.end,
                      style: TextStyle(fontWeight: FontWeight.w800, color: _included[i] ? c.ink : c.muted),
                    )
                  : TextField(
                      controller: _values[i],
                      textAlign: TextAlign.end,
                      textInputAction: TextInputAction.next,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: amountFormatters,
                      decoration: InputDecoration(
                        hintText: _mode == 'percent' ? '0' : (_mode == 'shares' ? '1' : '0'),
                        suffixText: _mode == 'percent' ? '%' : null,
                        isDense: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
            ),
            IconButton(
              tooltip: 'Remove this person',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.person_remove_alt_1_rounded, size: 20),
              onPressed: _names.length > 2 ? () => _removePerson(i) : null,
            ),
          ],
        ),
      );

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
                      Text(bill.title.isEmpty ? bill.payer : bill.title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: c.ink)),
                      const SizedBox(height: 2),
                      Text('${money(bill.totalCents / 100)} paid by ${bill.payer}', style: TextStyle(fontWeight: FontWeight.w700, color: c.ink)),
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
              Text(bill.notes, style: TextStyle(color: c.muted, fontSize: 12, fontStyle: FontStyle.italic, height: 1.35)),
            ],
            const SizedBox(height: 6),
            if (bill.settlements.isEmpty)
              Text('Everyone is settled.', style: TextStyle(color: c.muted, fontSize: 13))
            else
              for (final s in bill.settlements)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text('${s.from} pays ${s.to} ${money(s.cents / 100)}', style: TextStyle(fontSize: 13, color: c.ink)),
                ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(tooltip: 'Share this bill', icon: Icon(Icons.share_rounded, color: c.accentStart), onPressed: () => _shareBill(bill)),
                IconButton(tooltip: 'Edit this bill', icon: Icon(Icons.edit_rounded, color: c.accentStart), onPressed: () => _editBill(bill)),
                IconButton(tooltip: 'Delete this bill', icon: Icon(Icons.delete_outline_rounded, color: c.expense), onPressed: () => _deleteBill(bill.id)),
              ],
            ),
          ],
        ),
      );
}
