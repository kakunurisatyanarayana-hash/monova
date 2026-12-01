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

/// Team and wages for one field: who is on the team, each person's usual wage and head count,
/// groups, and the team leader (mestri) with commission. Daily attendance is entered on the Labour page.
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

  Future<void> _saveGroup() async {
    final name = _groupName.text.trim();
    final team = [for (final m in _members) m.worker];
    final problem = await saveTeamAsGroup(
      _store,
      name: name,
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_error!, style: TextStyle(color: c.expense, fontWeight: FontWeight.w600), textAlign: TextAlign.center),
                ),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Saving...' : 'Save team and wages', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _card(
            c,
            '1  Where',
            [
              OutlinedButton.icon(
                onPressed: () async {
                  final farm = await showFarmPicker(context);
                  if (farm == null) return;
                  _customer.text = farm.customer;
                  _field.text = farm.field;
                  _loadTeam();
                },
                icon: const Icon(Icons.search),
                label: const Text('Choose a saved farm'),
              ),
              const SizedBox(height: 10),
              TextField(controller: _customer, decoration: const InputDecoration(labelText: 'Customer name'), onChanged: (_) => _loadTeam()),
              const SizedBox(height: 10),
              TextField(controller: _field, decoration: const InputDecoration(labelText: 'Field name'), onChanged: (_) => _loadTeam()),
            ],
          ),
          _card(
            c,
            '2  People on the team',
            [
              if (_members.isEmpty) Text('No one on the team yet. Add people below.', style: TextStyle(color: c.muted)),
              for (final m in _members) _memberRow(c, m),
            ],
          ),
          _card(
            c,
            '3  Add people',
            [
              if (_groups.isNotEmpty) ...[
                Text('Add a whole group', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final g in _groups) ActionChip(label: Text('+ ${g.name} (${g.employeeIds.length})'), onPressed: () => _addGroup(g))],
                ),
                const SizedBox(height: 12),
              ],
              if (notOnTeam.isNotEmpty) ...[
                Text('Saved people', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final p in notOnTeam) ActionChip(label: Text('+ ${p.name}'), onPressed: () => _addPerson(p))],
                ),
                const SizedBox(height: 12),
              ],
              Text('Someone new', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(flex: 3, child: TextField(controller: _newName, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name'))),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextField(controller: _newWage, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Usual wage ₹')),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(onPressed: _addNewPerson, icon: const Icon(Icons.add)),
                ],
              ),
            ],
          ),
          _card(
            c,
            '4  Team leader (mestri) and commission',
            [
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
                      decoration: const InputDecoration(labelText: 'Commission on wages', suffixText: '%'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _perPerson,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Or per person per day', prefixText: '₹ '),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text('The leader earns this on the others\' work, and it is added to the leader\'s total on the Settle bills page.', style: TextStyle(color: c.muted, fontSize: 13)),
            ],
          ),
          _card(
            c,
            '5  Groups',
            [
              Text('Save everyone on the team as a group, so next time it is added with one tap.', style: TextStyle(color: c.muted)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: _groupName, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Group name', hintText: 'For example: Ravi team'))),
                  const SizedBox(width: 8),
                  FilledButton(onPressed: _members.isEmpty ? null : _saveGroup, child: const Text('Save group')),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _memberRow(MonovaColors c, _Member m) {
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
                Expanded(child: Text(m.worker.name, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.ink))),
                IconButton(tooltip: 'Remove from this field', onPressed: () => _removeMember(m), icon: Icon(Icons.person_remove_outlined, color: c.expense)),
              ],
            ),
            TextField(
              controller: m.wage,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Usual wage for a full day ₹', hintText: 'Leave empty to enter it each day'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('People in this entry', style: TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                IconButton.outlined(onPressed: m.heads > 1 ? () => setState(() => m.heads--) : null, icon: const Icon(Icons.remove)),
                SizedBox(width: 44, child: Text('${m.heads}', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.ink))),
                IconButton.outlined(onPressed: m.heads < 20 ? () => setState(() => m.heads++) : null, icon: const Icon(Icons.add)),
              ],
            ),
            if (m.heads > 1)
              Text('A family or group of ${m.heads}. The wage is paid for each person.', style: TextStyle(color: c.muted, fontSize: 13)),
          ],
        ),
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
