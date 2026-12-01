import 'package:flutter/material.dart';

import '../../core/agri/agri_model.dart';
import '../../core/agri/farm_store_json.dart';
import '../../core/agri/labour.dart';
import '../../core/agri/labour_entry.dart';
import '../../core/theme.dart';
import 'farm_picker.dart';

class _Member {
  _Member({required this.worker, required String wageText, required this.heads}) : wage = TextEditingController(text: wageText);

  final Worker worker;
  int heads;
  final TextEditingController wage;

  void dispose() => wage.dispose();
}

String _rupees(int? paise) {
  if (paise == null) return '';
  return paise % 100 == 0 ? '${paise ~/ 100}' : (paise / 100).toStringAsFixed(2);
}

/// Team and wages for one field. Three short sections: the field, the team, and the leader.
/// Daily attendance is entered on the Labour page.
class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key, this.customerName = '', this.fieldName = ''});

  final String customerName;
  final String fieldName;

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  final _store = FarmStore();
  final _customer = TextEditingController();
  final _field = TextEditingController();
  final _newName = TextEditingController();
  final _newWage = TextEditingController();
  final _groupName = TextEditingController();
  final _pct = TextEditingController();
  final _perPerson = TextEditingController();

  List<Worker> _people = const [];
  List<LabourGroup> _groups = const [];
  List<_Member> _members = [];
  String? _leaderName;
  String? _error;
  bool _saving = false;
  int _idCounter = 0;

  @override
  void initState() {
    super.initState();
    _customer.text = widget.customerName;
    _field.text = widget.fieldName;
    _loadAll();
  }

  @override
  void dispose() {
    for (final c in [_customer, _field, _newName, _newWage, _groupName, _pct, _perPerson]) {
      c.dispose();
    }
    for (final m in _members) {
      m.dispose();
    }
    super.dispose();
  }

  Future<void> _loadAll() async {
    _people = await _store.employees();
    _groups = await _store.groups();
    await _loadTeam();
  }

  Future<void> _loadTeam() async {
    if (_customer.text.trim().isEmpty || _field.text.trim().isEmpty) {
      if (mounted) setState(() {});
      return;
    }
    final found = await loadFieldTeam(_store, customerName: _customer.text, fieldName: _field.text);
    if (!mounted) return;
    setState(() {
      // A field with no saved team keeps whoever was already added on this screen.
      if (found.workers.isNotEmpty || _members.isEmpty) {
        for (final m in _members) {
          m.dispose();
        }
        _members = [
          for (final w in found.workers) _Member(worker: w, wageText: _rupees(w.defaultWagePaise), heads: w.headcount),
        ];
        _leaderName = found.leaderName;
        _pct.text = found.leaderPercent == 0 ? '' : '${found.leaderPercent}';
        _perPerson.text = _rupees(found.leaderPerPersonPaise == 0 ? null : found.leaderPerPersonPaise);
      }
    });
  }

  double get _pctValue => double.tryParse(_pct.text.trim()) ?? 0;
  int get _perPersonPaise => ((double.tryParse(_perPerson.text.trim()) ?? 0) * 100).round();

  void _addPerson(Worker w) {
    setState(() {
      _members = [..._members, _Member(worker: w, wageText: _rupees(w.defaultWagePaise), heads: w.headcount)];
    });
  }

  void _removeMember(_Member m) {
    setState(() {
      _members = _members.where((x) => x != m).toList();
      if (_leaderName == m.worker.name) _leaderName = null;
      m.dispose();
    });
  }

  void _addNewPerson() {
    final name = _newName.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Type the person\'s name first.');
      return;
    }
    if (_members.any((m) => m.worker.name.trim().toLowerCase() == name.toLowerCase())) {
      setState(() => _error = '$name is already on the team.');
      return;
    }
    final wage = double.tryParse(_newWage.text.trim());
    final w = Worker(id: 'new-${_idCounter++}-${DateTime.now().microsecondsSinceEpoch}', name: name, defaultWagePaise: wage == null ? null : (wage * 100).round());
    setState(() {
      _members = [..._members, _Member(worker: w, wageText: _rupees(w.defaultWagePaise), heads: 1)];
      _newName.clear();
      _newWage.clear();
      _error = null;
    });
  }

  void _addGroup(LabourGroup g) {
    final already = _members.map((m) => m.worker.id).toSet();
    final toAdd = [for (final id in g.employeeIds) if (!already.contains(id)) _people.where((p) => p.id == id).firstOrNull].whereType<Worker>();
    setState(() {
      for (final w in toAdd) {
        _members = [..._members, _Member(worker: w, wageText: _rupees(w.defaultWagePaise), heads: w.headcount)];
      }
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final team = [
      for (final m in _members)
        Worker(
          id: m.worker.id,
          name: m.worker.name,
          defaultWagePaise: () {
            final r = double.tryParse(m.wage.text.trim());
            return r == null || r < 0 ? null : (r * 100).round();
          }(),
          headcount: m.heads,
        ),
    ];
    final problem = await saveFieldTeam(
      _store,
      customerName: _customer.text,
      fieldName: _field.text,
      team: team,
      newId: () => '${DateTime.now().microsecondsSinceEpoch}${_idCounter++}',
      leaderName: _members.any((m) => m.worker.name == _leaderName) ? _leaderName : null,
      leaderPercent: _pctValue,
      leaderPerPersonPaise: _perPersonPaise,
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
    await _loadAll();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Team saved on this phone.')));
  }

  /// Asks for a name, then saves everyone on the team as a group for one-tap adding next time.
  Future<void> _saveGroupDialog() async {
    if (_members.isEmpty) return;
    _groupName.clear();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save as group'),
        content: TextField(
          controller: _groupName,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Group name', hintText: 'For example: Ravi team'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, _groupName.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    await _saveGroup();
  }

  Future<void> _saveGroup() async {
    final team = [for (final m in _members) m.worker];
    final problem = await saveTeamAsGroup(
      _store,
      name: _groupName.text.trim(),
      team: team,
      customerId: '',
      newId: () => '${DateTime.now().microsecondsSinceEpoch}${_idCounter++}',
    );
    if (!mounted) return;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    _groupName.clear();
    setState(() => _error = null);
    await _loadAll();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final onTeam = _members.map((m) => m.worker.id).toSet();
    final notOnTeam = _people.where((p) => !onTeam.contains(p.id) && !_members.any((m) => m.worker.name.toLowerCase() == p.name.toLowerCase())).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Team and wages')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: _pagePadding(context).copyWith(top: 8, bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_error!, style: TextStyle(color: c.expense, fontWeight: FontWeight.w600), textAlign: TextAlign.center),
                ),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                child: Text(_saving ? 'Saving...' : 'Save team and wages', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: _pagePadding(context),
        children: [
              _card(c, 'Field', [
                Row(
                  children: [
                    Expanded(
                      child: TextField(controller: _customer, decoration: const InputDecoration(labelText: 'Customer'), onChanged: (_) => _loadTeam()),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(controller: _field, decoration: const InputDecoration(labelText: 'Field'), onChanged: (_) => _loadTeam()),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      final farm = await showFarmPicker(context);
                      if (farm == null) return;
                      _customer.text = farm.customer;
                      _field.text = farm.field;
                      _loadTeam();
                    },
                    icon: const Icon(Icons.search, size: 18),
                    label: const Text('Choose a saved farm'),
                  ),
                ),
              ]),
              _card(c, 'Team', [
                if (_members.isEmpty) Text('No one on the team yet.', style: TextStyle(color: c.muted)),
                for (final m in _members) _memberRow(c, m),
                const SizedBox(height: 12),
                Text('Add people', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final g in _groups) ActionChip(label: Text('+ ${g.name} (${g.employeeIds.length})'), onPressed: () => _addGroup(g)),
                    for (final p in notOnTeam) ActionChip(label: Text('+ ${p.name}'), onPressed: () => _addPerson(p)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(controller: _newName, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'New person')),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _newWage,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Wage ₹'),
                      ),
                    ),
                    IconButton.filled(tooltip: 'Add person', onPressed: _addNewPerson, icon: const Icon(Icons.add)),
                  ],
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _members.isEmpty ? null : _saveGroupDialog,
                    icon: const Icon(Icons.group_add_outlined, size: 18),
                    label: const Text('Save this team as a group'),
                  ),
                ),
              ]),
              _card(c, 'Team leader (mestri)', [
                if (_members.isEmpty) Text('Add the team first.', style: TextStyle(color: c.muted)),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in _members)
                      ChoiceChip(
                        label: Text(m.worker.name),
                        selected: _leaderName == m.worker.name,
                        onSelected: (_) => setState(() => _leaderName = _leaderName == m.worker.name ? null : m.worker.name),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _pct,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Commission', suffixText: '%'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _perPerson,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Or per person', prefixText: '₹ '),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('The leader earns this on the others\' work. It is added to the leader\'s total on Settle bills.', style: TextStyle(color: c.muted, fontSize: 12)),
              ]),
        ],
      ),
    );
  }

  /// Side space that keeps the content at most [_maxWidth] wide, centred on tablets and web.
  EdgeInsets _pagePadding(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final side = width > _maxWidth ? (width - _maxWidth) / 2 : 16.0;
    return EdgeInsets.fromLTRB(side, 8, side, 24);
  }

  /// One person: name, how many people the entry covers, the usual wage, and remove. Rows are separated by lines, not boxes.
  Widget _memberRow(MonovaColors c, _Member m) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.border))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(m.worker.name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.ink))),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, size: 20),
                tooltip: 'Remove from this field',
                onPressed: () => _removeMember(m),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: m.wage,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Usual wage a day ₹', isDense: true),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              IconButton.outlined(visualDensity: VisualDensity.compact, onPressed: m.heads > 1 ? () => setState(() => m.heads--) : null, icon: const Icon(Icons.remove, size: 18)),
              SizedBox(width: 30, child: Text('${m.heads}', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.ink))),
              IconButton.outlined(visualDensity: VisualDensity.compact, onPressed: m.heads < 20 ? () => setState(() => m.heads++) : null, icon: const Icon(Icons.add, size: 18)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _card(MonovaColors c, String title, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.raised,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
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

/// The widest the team page gets. On tablets and web the controls stay at phone width instead of stretching.
const _maxWidth = 560.0;
