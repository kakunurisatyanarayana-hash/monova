import 'package:flutter/material.dart';

import '../../core/agri/agri_model.dart';
import '../../core/agri/farm_hierarchy.dart';
import '../../core/agri/farm_store_json.dart';
import '../../core/agri/labour_entry.dart';
import '../../core/theme.dart';
import 'farm_picker.dart';
import 'labour_history.dart';
import 'settle_screen.dart';
import 'team_screen.dart';

/// One person's line for today: did they come, full or half day, and the wage.
class _Line {
  _Line({required String wageText}) : wage = TextEditingController(text: wageText);

  bool came = true;

  /// false = full day, true = half day.
  bool half = false;
  final TextEditingController wage;

  void dispose() => wage.dispose();
}

String _rupees(int? paise) {
  if (paise == null) return '';
  return paise % 100 == 0 ? '${paise ~/ 100}' : (paise / 100).toStringAsFixed(2);
}

String _dayText(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// The Labour tab: pick the farm and day, tick who came, enter each wage, save.
/// The team itself (who is on it, usual wages, groups, leader) is managed on the Team and wages screen.
class LabourEntryScreen extends StatefulWidget {
  const LabourEntryScreen({super.key});

  @override
  State<LabourEntryScreen> createState() => _LabourEntryScreenState();
}

class _LabourEntryScreenState extends State<LabourEntryScreen> {
  final _store = FarmStore();
  final _customer = TextEditingController();
  final _field = TextEditingController();

  DateTime _day = _today();
  List<Customer> _customers = const [];
  List<Field> _fields = const [];
  List<Worker> _team = const [];
  final Map<String, _Line> _lines = {};
  DateTime? _lastDay;
  int _loadRequest = 0;
  String? _error;
  bool _saving = false;
  int _idCounter = 0;

  /// 0 = Enter a day, 1 = History.
  int _tab = 0;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    _loadKnown();
  }

  @override
  void dispose() {
    _customer.dispose();
    _field.dispose();
    for (final l in _lines.values) {
      l.dispose();
    }
    super.dispose();
  }

  Future<void> _loadKnown() async {
    final customers = await _store.customers();
    final fields = await _store.fields();
    if (!mounted) return;
    setState(() {
      _customers = customers;
      _fields = fields;
    });
    await _loadTeam();
  }

  /// Loads the team of the field typed in, with the last day's wage as the default for each person.
  Future<void> _loadTeam() async {
    final request = ++_loadRequest;
    if (_customer.text.trim().isEmpty || _field.text.trim().isEmpty) {
      setState(() {
        _team = const [];
        _lastDay = null;
      });
      return;
    }
    final found = await loadFieldTeam(_store, customerName: _customer.text, fieldName: _field.text);
    if (!mounted || request != _loadRequest) return;
    setState(() {
      _team = found.workers;
      _lastDay = found.lastDay;
      for (final l in _lines.values) {
        l.dispose();
      }
      _lines.clear();
      for (final w in _team) {
        final last = found.lastDayEntries[w.id];
        _lines[w.id] = _Line(wageText: _rupees(last?.wagePaise ?? w.defaultWagePaise));
      }
    });
  }

  _Line _line(Worker w) => _lines.putIfAbsent(w.id, () => _Line(wageText: _rupees(w.defaultWagePaise)));

  int? _wagePaise(_Line l) {
    final r = double.tryParse(l.wage.text.trim());
    return r == null || r < 0 ? null : (r * 100).round();
  }

  Customer? get _matchedCustomer {
    final name = _customer.text.trim().toLowerCase();
    for (final c in _customers) {
      if (c.name.trim().toLowerCase() == name) return c;
    }
    return null;
  }

  List<String> get _fieldSuggestions {
    final cu = _matchedCustomer;
    if (cu == null) return const [];
    return _fields.where((f) => f.customerId == cu.id).map((f) => f.name).toList();
  }

  List<String> get _customerSuggestions {
    final typed = _customer.text.trim().toLowerCase();
    if (typed.isEmpty || _matchedCustomer != null) return const [];
    return _customers.where((c) => c.name.toLowerCase().contains(typed)).map((c) => c.name).take(6).toList();
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(2020), lastDate: _today());
    if (picked != null) setState(() => _day = DateTime(picked.year, picked.month, picked.day));
  }

  Future<void> _openTeam() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TeamScreen(customerName: _customer.text, fieldName: _field.text)));
    await _loadKnown();
  }

  Future<void> _openSettle() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettleScreen()));
  }

  Future<void> _save() async {
    if (_team.isEmpty) {
      setState(() => _error = 'No one is on this field\'s team yet. Tap Team and wages to add people.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final people = [
      for (final w in _team)
        LabourDayPerson(
          name: w.name,
          present: _line(w).came,
          wagePaise: _line(w).came ? _wagePaise(_line(w)) : null,
          people: w.headcount,
          dayFraction: _line(w).came && _line(w).half ? 0.5 : 1,
        ),
    ];
    final problem = await saveLabourDay(
      _store,
      customerName: _customer.text,
      fieldName: _field.text,
      day: _day,
      today: _today(),
      people: people,
      newId: () => '${DateTime.now().microsecondsSinceEpoch}${_idCounter++}',
    );
    if (!mounted) return;
    if (problem != null) {
      setState(() {
        _saving = false;
        _error = problem;
      });
      return;
    }
    setState(() => _saving = false);
    await _loadTeam();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved on this phone.')));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    var came = 0, pending = 0, total = 0;
    for (final w in _team) {
      final l = _line(w);
      if (!l.came) continue;
      came++;
      final wage = _wagePaise(l);
      if (wage == null) {
        pending++;
      } else {
        total += (wage * w.headcount * (l.half ? 0.5 : 1)).round();
      }
    }

    return Scaffold(
      bottomNavigationBar: _tab != 0 || (_team.isEmpty && _customer.text.isEmpty)
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(_error!, style: TextStyle(color: c.expense, fontWeight: FontWeight.w600), textAlign: TextAlign.center),
                      ),
                    Text(
                      '$came came  ·  ₹ ${(total / 100).toStringAsFixed(2)}${pending > 0 ? '  ·  $pending wage${pending == 1 ? '' : 's'} pending' : ''}',
                      style: TextStyle(color: c.muted),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: _saving ? null : _save,
                        child: Text(_saving ? 'Saving...' : 'Save this day', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SegmentedButton<int>(
              segments: const [ButtonSegment(value: 0, label: Text('Enter a day')), ButtonSegment(value: 1, label: Text('History'))],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
          ),
          Expanded(
            child: _tab == 1
                ? const LabourHistoryView()
                : ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: _tile(c,
                    icon: Icons.groups_outlined,
                    title: 'Team and wages',
                    text: 'Add people, groups and the leader. Enter each day\'s wages here.',
                    onTap: _openTeam),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _tile(c,
                    icon: Icons.receipt_long_outlined,
                    title: 'Settle bills',
                    text: 'See what is owed, pay people and close bills.',
                    onTap: _openSettle),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _card(c, '1  Where', [
            OutlinedButton.icon(
              onPressed: () async {
                final farm = await showFarmPicker(context);
                if (farm == null) return;
                _customer.text = farm.customer;
                _field.text = farm.field;
                setState(() {});
                _loadTeam();
              },
              icon: const Icon(Icons.search),
              label: const Text('Choose a saved farm'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _customer,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Customer name'),
              onChanged: (_) {
                setState(() {});
                _loadTeam();
              },
            ),
            if (_customerSuggestions.isNotEmpty) _chips(_customerSuggestions, (s) {
              _customer.text = s;
              setState(() {});
              _loadTeam();
            }),
            const SizedBox(height: 10),
            TextField(
              controller: _field,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Field name'),
              onChanged: (_) {
                setState(() {});
                _loadTeam();
              },
            ),
            if (_fieldSuggestions.isNotEmpty) _chips(_fieldSuggestions, (s) {
              _field.text = s;
              setState(() {});
              _loadTeam();
            }),
          ]),
          _card(c, '2  Day', [
            OutlinedButton.icon(
              onPressed: _pickDay,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(_dayText(_day), style: const TextStyle(fontSize: 16)),
            ),
          ]),
          _card(c, '3  Who came today', [
            if (_team.isEmpty)
              Text(
                _customer.text.trim().isEmpty || _field.text.trim().isEmpty
                    ? 'Type the customer and field first.'
                    : 'No one is on this field\'s team yet. Tap Team and wages to add people.',
                style: TextStyle(color: c.muted),
              ),
            if (_lastDay != null) Text('Wages are filled from ${_dayText(_lastDay!)}. Change any of them.', style: TextStyle(color: c.muted, fontSize: 13)),
            const SizedBox(height: 8),
            for (final w in _team) _personRow(c, w),
          ]),
        ],
      ),
          ),
        ],
      ),
    );
  }

  Widget _personRow(MonovaColors c, Worker w) {
    final l = _line(w);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: c.base,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: c.border)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(w.headcount > 1 ? '${w.name}  (${w.headcount} people)' : w.name, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.ink)),
                ),
                InkWell(
                  onTap: () => setState(() => l.came = !l.came),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 96,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: l.came ? c.accentStart : c.raised,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: l.came ? c.accentStart : c.border),
                    ),
                    child: Text(l.came ? 'Came' : 'Absent', style: TextStyle(fontWeight: FontWeight.w800, color: l.came ? Colors.white : c.muted)),
                  ),
                ),
              ],
            ),
            if (l.came) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  ChoiceChip(label: const Text('Full day'), selected: !l.half, onSelected: (_) => setState(() => l.half = false)),
                  const SizedBox(width: 8),
                  ChoiceChip(label: const Text('Half day'), selected: l.half, onSelected: (_) => setState(() => l.half = true)),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: l.wage,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Wage ₹ (full day)', hintText: 'Empty = pending', helperText: w.headcount > 1 ? 'Paid for each of the ${w.headcount} people' : null),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// A big tile with an icon, a title and one line of text. Used for the main actions of a page.
  Widget _tile(MonovaColors c, {required IconData icon, required String title, required String text, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(radius: 22, backgroundColor: c.accentStart.withValues(alpha: 0.15), child: Icon(icon, color: c.accentStart)),
            const SizedBox(height: 14),
            Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.ink)),
            const SizedBox(height: 4),
            Text(text, style: TextStyle(color: c.muted, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _chips(List<String> names, void Function(String) onTap) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [for (final n in names) ActionChip(label: Text(n), onPressed: () => onTap(n))],
      ),
    );
  }

  Widget _card(MonovaColors c, String title, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: c.raised,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: c.border)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.ink)),
              const SizedBox(height: 12),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}
