import 'package:flutter/material.dart';

import '../../core/i18n.dart';

import '../../shared/calendar_nav.dart';

import '../../core/agri/agri_model.dart';
import '../../core/agri/farm_hierarchy.dart';
import '../../core/agri/farm_store_json.dart';
import '../../core/agri/labour_entry.dart';
import '../../core/theme.dart';
import 'farm_picker.dart';
import 'labour_history.dart';
import 'settle_screen.dart';
import 'team_screen.dart';

/// One person's line for the day: came or not, full or half day, and the wage for the day.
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

/// The widest the labour page gets. On tablets and web it stays at phone width instead of stretching.
const _maxWidth = 560.0;

/// The Labour tab: pick the farm and day, mark who came, enter each day's wage, save.
/// The team itself (who is on it, groups, leader) is managed on the Team and wages screen.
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
    final picked = await pickDate(context: context, initialDate: _day, firstDate: DateTime(2020), lastDate: _today());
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
      setState(() => _error = tr('farm_no_team_err'));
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('farm_saved_phone'))));
  }

  /// Side space that keeps the content at most [_maxWidth] wide, measured from the space the page really has.
  EdgeInsets _sidePadding(double width) {
    final side = width > _maxWidth ? (width - _maxWidth) / 2 : 16.0;
    return EdgeInsets.fromLTRB(side, 8, side, 24);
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
    final showSave = _tab == 0 && _team.isNotEmpty;

    return Scaffold(
      bottomNavigationBar: !showSave
          ? null
          : SafeArea(
              child: Center(
                heightFactor: 1,
                child: SizedBox(
                  width: double.infinity,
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
                        '${trf('farm_came_summary', {'n': came, 'amt': '₹ ${(total / 100).toStringAsFixed(2)}'})}${pending > 0 ? '  ·  ${trf(pending == 1 ? 'farm_wage_missing_one' : 'farm_wage_missing_many', {'n': pending})}' : ''}',
                        style: TextStyle(color: c.muted),
                      ),
                      const SizedBox(height: 6),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                        child: Text(_saving ? tr('farm_saving') : tr('farm_save_day'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                ),
                ),
              ),
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxWidth),
                child: SegmentedButton<int>(
                  segments: [ButtonSegment(value: 0, label: Text(tr('farm_enter_day'))), ButtonSegment(value: 1, label: Text(tr('farm_history')))],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
              ),
            ),
          ),
          Expanded(
            child: _tab == 1
                ? const LabourHistoryView()
                : LayoutBuilder(
                  builder: (context, cons) => ListView(
                    padding: _sidePadding(cons.maxWidth),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _openTeam,
                              icon: const Icon(Icons.groups_outlined, size: 18),
                              label: Text(tr('farm_team_wages_title')),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _openSettle,
                              icon: const Icon(Icons.receipt_long_outlined, size: 18),
                              label: Text(tr('farm_settle_title')),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _card(c, tr('farm_where'), [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _customer,
                                textCapitalization: TextCapitalization.words,
                                decoration: InputDecoration(labelText: tr('farm_sec_customer'), isDense: true),
                                onChanged: (_) {
                                  setState(() {});
                                  _loadTeam();
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _field,
                                textCapitalization: TextCapitalization.words,
                                decoration: InputDecoration(labelText: tr('farm_sec_field'), isDense: true),
                                onChanged: (_) {
                                  setState(() {});
                                  _loadTeam();
                                },
                              ),
                            ),
                          ],
                        ),
                        if (_customerSuggestions.isNotEmpty) _chips(_customerSuggestions, (s) {
                          _customer.text = s;
                          setState(() {});
                          _loadTeam();
                        }),
                        if (_fieldSuggestions.isNotEmpty) _chips(_fieldSuggestions, (s) {
                          _field.text = s;
                          setState(() {});
                          _loadTeam();
                        }),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () async {
                              final farm = await showFarmPicker(context);
                              if (farm == null) return;
                              _customer.text = farm.customer;
                              _field.text = farm.field;
                              setState(() {});
                              _loadTeam();
                            },
                            icon: const Icon(Icons.search, size: 18),
                            label: Text(tr('farm_choose_saved')),
                          ),
                        ),
                      ]),
                      _card(c, tr('farm_sec_day'), [
                        Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: _pickDay,
                              icon: const Icon(Icons.calendar_today_outlined, size: 16),
                              label: Text(_dayText(_day)),
                            ),
                            const SizedBox(width: 10),
                            if (_lastDay != null)
                              Expanded(
                                child: Text(trf('farm_wages_copied', {'date': _dayText(_lastDay!)}), style: TextStyle(color: c.muted, fontSize: 12)),
                              ),
                          ],
                        ),
                      ]),
                      _card(c, tr('farm_who_came'), [
                        if (_team.isEmpty)
                          Text(
                            _customer.text.trim().isEmpty || _field.text.trim().isEmpty
                                ? tr('farm_type_cust_field')
                                : tr('farm_no_team_err'),
                            style: TextStyle(color: c.muted),
                          ),
                        for (final w in _team) _personRow(c, w),
                      ]),
                    ],
                  ),
                ),
          ),
        ],
      ),
    );
  }

  /// One person in two short lines: name with Came or Absent, then Full or Half day with the wage for the day.
  Widget _personRow(MonovaColors c, Worker w) {
    final l = _line(w);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.border))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  w.headcount > 1 ? '${w.name} (${w.headcount})' : w.name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.ink),
                ),
              ),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [ButtonSegment(value: true, label: Text(tr('farm_came'))), ButtonSegment(value: false, label: Text(tr('farm_absent')))],
                selected: {l.came},
                onSelectionChanged: (s) => setState(() => l.came = s.first),
              ),
            ],
          ),
          if (l.came) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [ButtonSegment(value: false, label: Text(tr('farm_full'))), ButtonSegment(value: true, label: Text(tr('farm_half')))],
                  selected: {l.half},
                  onSelectionChanged: (s) => setState(() => l.half = s.first),
                ),
                const Spacer(),
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: l.wage,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textAlign: TextAlign.end,
                    decoration: InputDecoration(labelText: tr('farm_wage_rs'), isDense: true, hintText: w.headcount > 1 ? tr('farm_each') : null),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
          ],
        ],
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
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.ink)),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}
