import 'package:flutter/material.dart';

import '../../core/agri/agri_model.dart';
import '../../core/agri/farm_hierarchy.dart';
import '../../core/agri/farm_manage.dart';
import '../../core/agri/farm_store_json.dart';
import '../../core/agri/labour.dart';
import '../../core/theme.dart';

/// Edit and delete for the saved customers, fields, people and groups, and the recycle bin.
class ManageScreen extends StatefulWidget {
  const ManageScreen({super.key, this.embedded = false});

  /// True when shown inside the Farm tabs, so it has no app bar of its own.
  final bool embedded;

  @override
  State<ManageScreen> createState() => _ManageScreenState();
}

class _ManageScreenState extends State<ManageScreen> {
  final _store = FarmStore();
  List<Customer> _customers = const [];
  List<Field> _fields = const [];
  List<Worker> _people = const [];
  List<LabourGroup> _groups = const [];
  List<Map<String, dynamic>> _bin = const [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final customers = await _store.customers();
    final fields = await _store.fields();
    final people = await _store.employees();
    final groups = await _store.groups();
    final bin = await _store.trashItems();
    if (!mounted) return;
    setState(() {
      _customers = customers;
      _fields = fields;
      _people = people;
      _groups = groups;
      _bin = bin;
    });
  }

  void _say(String? problem, String ok) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem ?? ok)));
  }

  Future<bool> _confirm(String title, String body) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    const bar = TabBar(isScrollable: true, tabs: [Tab(text: 'Customers'), Tab(text: 'Fields'), Tab(text: 'People'), Tab(text: 'Groups'), Tab(text: 'Recycle bin')]);
    final views = TabBarView(
          children: [
            _list([for (final c in _customers) _row(title: c.name, subtitle: [c.mobile, c.village].where((s) => s.isNotEmpty).join(' · '), onEdit: () => _editCustomer(c), onDelete: () => _deleteCustomer(c))]),
            _list([
              for (final f in _fields)
                _row(
                  title: f.name,
                  subtitle: '${_customers.where((c) => c.id == f.customerId).map((c) => c.name).firstOrNull ?? '-'}${f.village.isEmpty ? '' : ' · ${f.village}'}${f.areaAcres == null ? '' : ' · ${f.areaAcres} acres'}',
                  onEdit: () => _editField(f),
                  onDelete: () => _deleteField(f),
                ),
            ]),
            _list([
              for (final p in _people)
                _row(
                  title: p.name,
                  subtitle: '${p.headcount > 1 ? 'Family of ${p.headcount}' : 'One person'}${p.defaultWagePaise == null ? '' : ' · usual wage ₹ ${(p.defaultWagePaise! / 100).toStringAsFixed(2)}'}',
                  onEdit: () => _editPerson(p),
                  onDelete: () => _deletePerson(p),
                ),
            ]),
            _list([
              for (final g in _groups)
                _row(title: g.name, subtitle: '${g.employeeIds.length} people', onEdit: () => _editGroup(g), onDelete: () => _deleteGroup(g)),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton.icon(onPressed: () => _editGroup(null), icon: const Icon(Icons.group_add_outlined), label: const Text('New group')),
              ),
            ]),
            _binList(),
          ],
        );
    return DefaultTabController(
      length: 5,
      child: widget.embedded
          ? Column(children: [bar, Expanded(child: views)])
          : Scaffold(appBar: AppBar(title: const Text('Manage records'), bottom: bar), body: views),
    );
  }

  Widget _list(List<Widget> children) {
    if (children.where((w) => w is! Padding).isEmpty) {
      return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Nothing saved here yet.', textAlign: TextAlign.center)));
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: children);
  }

  Widget _row({required String title, required String subtitle, required VoidCallback onEdit, required VoidCallback onDelete}) {
    final c = context.monova;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: c.raised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: c.border)),
      child: ListTile(
        title: Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: c.ink)),
        subtitle: subtitle.isEmpty ? null : Text(subtitle, style: TextStyle(color: c.muted)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(tooltip: 'Edit', onPressed: onEdit, icon: const Icon(Icons.edit_outlined)),
            IconButton(tooltip: 'Delete', onPressed: onDelete, icon: Icon(Icons.delete_outline, color: c.expense)),
          ],
        ),
      ),
    );
  }

  Widget _binList() {
    final c = context.monova;
    if (_bin.isEmpty) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('The recycle bin is empty. Deleted items wait here and can be restored.', style: TextStyle(color: c.muted), textAlign: TextAlign.center)));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        for (final item in _bin)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            elevation: 0,
            color: c.raised,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: c.border)),
            child: ListTile(
              title: Text('${item['label']}', style: TextStyle(fontWeight: FontWeight.w800, color: c.ink)),
              subtitle: Text(
                '${_kindLabel('${item['kind']}')}${('${item['reason']}').isEmpty ? '' : ' · ${item['reason']}'}',
                style: TextStyle(color: c.muted),
              ),
              trailing: Wrap(
                spacing: 4,
                children: [
                  TextButton(onPressed: () => _restore('${item['id']}'), child: const Text('Restore')),
                  IconButton(tooltip: 'Delete for good', onPressed: () => _deleteForever('${item['id']}', '${item['label']}'), icon: Icon(Icons.delete_forever_outlined, color: c.expense)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  String _kindLabel(String kind) => switch (kind) {
        'customer' => 'Customer',
        'field' => 'Field',
        'employee' => 'Person',
        'group' => 'Group',
        'lot' => 'Lot',
        _ => kind,
      };

  // ------------------------------------------------------------ edit dialogs

  Future<void> _editCustomer(Customer cu) async {
    final name = TextEditingController(text: cu.name);
    final mobile = TextEditingController(text: cu.mobile);
    final village = TextEditingController(text: cu.village);
    final notes = TextEditingController(text: cu.notes);
    final ok = await _formDialog('Edit customer', [
      _text(name, 'Name', capitalize: true),
      _text(mobile, 'Mobile number (optional)', phone: true),
      _text(village, 'Village'),
      _text(notes, 'Notes'),
    ]);
    if (ok) {
      final problem = await updateCustomer(_store, cu.copy(name: name.text, mobile: mobile.text, village: village.text, notes: notes.text));
      _say(problem, 'Customer saved.');
      await _reload();
    }
    _disposeAll([name, mobile, village, notes]);
  }

  Future<void> _editField(Field f) async {
    final name = TextEditingController(text: f.name);
    final village = TextEditingController(text: f.village);
    final area = TextEditingController(text: f.areaAcres?.toString() ?? '');
    final notes = TextEditingController(text: f.notes);
    final ok = await _formDialog('Edit field', [
      _text(name, 'Field name', capitalize: true),
      _text(village, 'Village'),
      _text(area, 'Area in acres (optional)', decimal: true),
      _text(notes, 'Notes'),
    ]);
    if (ok) {
      final areaValue = double.tryParse(area.text.trim());
      final problem = await updateField(
        _store,
        Field(id: f.id, customerId: f.customerId, name: name.text.trim(), location: f.location, village: village.text.trim(), areaAcres: areaValue, notes: notes.text.trim(), active: f.active),
      );
      _say(problem, 'Field saved.');
      await _reload();
    }
    _disposeAll([name, village, area, notes]);
  }

  Future<void> _editPerson(Worker p) async {
    final name = TextEditingController(text: p.name);
    final wage = TextEditingController(text: p.defaultWagePaise == null ? '' : (p.defaultWagePaise! / 100).toStringAsFixed(p.defaultWagePaise! % 100 == 0 ? 0 : 2));
    final heads = TextEditingController(text: '${p.headcount}');
    final ok = await _formDialog('Edit person', [
      _text(name, 'Name', capitalize: true),
      _text(wage, 'Usual wage for one person, full day ₹ (optional)', decimal: true),
      _text(heads, 'How many people (family or group)', number: true),
    ]);
    if (ok) {
      final w = double.tryParse(wage.text.trim());
      final problem = await updateEmployee(
        _store,
        Worker(id: p.id, name: name.text.trim(), defaultWagePaise: w == null ? null : (w * 100).round(), headcount: int.tryParse(heads.text.trim()) ?? 0),
      );
      _say(problem, 'Person saved.');
      await _reload();
    }
    _disposeAll([name, wage, heads]);
  }

  Future<void> _editGroup(LabourGroup? g) async {
    final name = TextEditingController(text: g?.name ?? '');
    final chosen = <String>{...?g?.employeeIds};
    var saved = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(g == null ? 'New group' : 'Edit group'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _text(name, 'Group name', capitalize: true),
                const SizedBox(height: 8),
                if (_people.isEmpty) const Text('Add people first, on the labour page.'),
                for (final p in _people)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(p.name),
                    value: chosen.contains(p.id),
                    onChanged: (v) => setD(() => v == true ? chosen.add(p.id) : chosen.remove(p.id)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                saved = true;
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (saved) {
      final problem = g == null
          ? await _addGroup(name.text, chosen.toList())
          : await updateGroup(_store, LabourGroup(id: g.id, customerId: g.customerId, name: name.text.trim(), employeeIds: chosen.toList()));
      _say(problem, 'Group saved.');
      await _reload();
    }
    _disposeAll([name]);
  }

  Future<String?> _addGroup(String name, List<String> members) async {
    if (name.trim().isEmpty) return 'Enter the group name.';
    final all = await _store.groups();
    if (all.any((x) => x.name.trim().toLowerCase() == name.trim().toLowerCase())) return 'A group with this name already exists.';
    // Groups are not tied to one customer here; the labour page shows every group.
    const customerId = '';
    await _store.saveGroups([...all, LabourGroup(id: 'g${DateTime.now().microsecondsSinceEpoch}', customerId: customerId, name: name.trim(), employeeIds: members)]);
    return null;
  }

  // ------------------------------------------------------------ delete

  Future<void> _deleteCustomer(Customer c) async {
    if (!await _confirm('Delete ${c.name}?', 'The customer goes to the recycle bin and can be restored from there.')) return;
    _say(await deleteCustomer(_store, c.id), 'Moved to the recycle bin.');
    await _reload();
  }

  Future<void> _deleteField(Field f) async {
    if (!await _confirm('Delete ${f.name}?', 'The field goes to the recycle bin and can be restored from there.')) return;
    _say(await deleteField(_store, f.id), 'Moved to the recycle bin.');
    await _reload();
  }

  Future<void> _deletePerson(Worker p) async {
    if (!await _confirm('Delete ${p.name}?', 'The person goes to the recycle bin and can be restored from there.')) return;
    _say(await deleteEmployee(_store, p.id), 'Moved to the recycle bin.');
    await _reload();
  }

  Future<void> _deleteGroup(LabourGroup g) async {
    if (!await _confirm('Delete group ${g.name}?', 'The group goes to the recycle bin. Its people are not deleted.')) return;
    _say(await deleteGroup(_store, g.id), 'Moved to the recycle bin.');
    await _reload();
  }

  Future<void> _restore(String id) async {
    _say(await restoreFromBin(_store, id), 'Restored.');
    await _reload();
  }

  Future<void> _deleteForever(String id, String label) async {
    if (!await _confirm('Delete $label for good?', 'It cannot be restored after this.')) return;
    await deleteForever(_store, id);
    await _reload();
  }

  // ------------------------------------------------------------ dialog helpers

  Widget _text(TextEditingController c, String label, {bool capitalize = false, bool phone = false, bool decimal = false, bool number = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          textCapitalization: capitalize ? TextCapitalization.words : TextCapitalization.sentences,
          keyboardType: phone
              ? TextInputType.phone
              : decimal
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : number
                      ? TextInputType.number
                      : TextInputType.text,
          decoration: InputDecoration(labelText: label),
        ),
      );

  Future<bool> _formDialog(String title, List<Widget> fields) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: fields)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    return ok == true;
  }

  void _disposeAll(List<TextEditingController> cs) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in cs) {
        c.dispose();
      }
    });
  }
}
