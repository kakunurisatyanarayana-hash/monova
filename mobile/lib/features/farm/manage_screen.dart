import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';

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
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('common_delete')),
          ),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    final bar = TabBar(isScrollable: true, tabs: [Tab(text: tr('farm_tab_customers')), Tab(text: tr('farm_tab_fields')), Tab(text: tr('farm_tab_people')), Tab(text: tr('farm_tab_groups')), Tab(text: tr('farm_tab_bin'))]);
    final views = TabBarView(
          children: [
            _list([for (final c in _customers) _row(title: c.name, subtitle: [c.mobile, c.village].where((s) => s.isNotEmpty).join(' · '), onEdit: () => _editCustomer(c), onDelete: () => _deleteCustomer(c))]),
            _list([
              for (final f in _fields)
                _row(
                  title: f.name,
                  subtitle: '${_customers.where((c) => c.id == f.customerId).map((c) => c.name).firstOrNull ?? '-'}${f.village.isEmpty ? '' : ' · ${f.village}'}${f.areaAcres == null ? '' : ' · ${trf('farm_acres', {'n': f.areaAcres})}'}',
                  onEdit: () => _editField(f),
                  onDelete: () => _deleteField(f),
                ),
            ]),
            _list([
              for (final p in _people)
                _row(
                  title: p.name,
                  subtitle: '${p.headcount > 1 ? trf('farm_family_of', {'n': p.headcount}) : tr('farm_one_person')}${p.defaultWagePaise == null ? '' : ' · ${trf('farm_usual_wage', {'amt': (p.defaultWagePaise! / 100).toStringAsFixed(2)})}'}',
                  onEdit: () => _editPerson(p),
                  onDelete: () => _deletePerson(p),
                ),
            ]),
            _list([
              for (final g in _groups)
                _row(title: g.name, subtitle: trf('farm_people_count', {'n': g.employeeIds.length}), onEdit: () => _editGroup(g), onDelete: () => _deleteGroup(g)),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton.icon(onPressed: () => _editGroup(null), icon: const Icon(Icons.group_add_outlined), label: Text(tr('farm_new_group'))),
              ),
            ]),
            _binList(),
          ],
        );
    return DefaultTabController(
      length: 5,
      child: widget.embedded
          ? Column(children: [bar, Expanded(child: views)])
          : Scaffold(appBar: AppBar(title: MonovaPageTitle(tr('farm_manage_title')), bottom: bar), body: views),
    );
  }

  Widget _list(List<Widget> children) {
    if (children.where((w) => w is! Padding).isEmpty) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(tr('farm_nothing_saved'), textAlign: TextAlign.center)));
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
            IconButton(tooltip: tr('farm_edit'), onPressed: onEdit, icon: const Icon(Icons.edit_outlined)),
            IconButton(tooltip: tr('common_delete'), onPressed: onDelete, icon: Icon(Icons.delete_outline, color: c.expense)),
          ],
        ),
      ),
    );
  }

  Widget _binList() {
    final c = context.monova;
    if (_bin.isEmpty) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(tr('farm_bin_empty'), style: TextStyle(color: c.muted), textAlign: TextAlign.center)));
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
                  TextButton(onPressed: () => _restore('${item['id']}'), child: Text(tr('farm_restore'))),
                  IconButton(tooltip: tr('farm_delete_forever'), onPressed: () => _deleteForever('${item['id']}', '${item['label']}'), icon: Icon(Icons.delete_forever_outlined, color: c.expense)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  String _kindLabel(String kind) => switch (kind) {
        'customer' => tr('farm_sec_customer'),
        'field' => tr('farm_sec_field'),
        'employee' => tr('farm_kind_person'),
        'group' => tr('farm_kind_group'),
        'lot' => tr('farm_kind_lot'),
        _ => kind,
      };

  // ------------------------------------------------------------ edit dialogs

  Future<void> _editCustomer(Customer cu) async {
    final name = TextEditingController(text: cu.name);
    final mobile = TextEditingController(text: cu.mobile);
    final village = TextEditingController(text: cu.village);
    final notes = TextEditingController(text: cu.notes);
    final ok = await _formDialog(tr('farm_edit_customer'), [
      _text(name, tr('farm_name'), capitalize: true),
      _text(mobile, tr('farm_mobile_opt'), phone: true),
      _text(village, tr('farm_village')),
      _text(notes, tr('farm_notes')),
    ]);
    if (ok) {
      final problem = await updateCustomer(_store, cu.copy(name: name.text, mobile: mobile.text, village: village.text, notes: notes.text));
      _say(problem, tr('farm_customer_saved'));
      await _reload();
    }
    _disposeAll([name, mobile, village, notes]);
  }

  Future<void> _editField(Field f) async {
    final name = TextEditingController(text: f.name);
    final village = TextEditingController(text: f.village);
    final area = TextEditingController(text: f.areaAcres?.toString() ?? '');
    final notes = TextEditingController(text: f.notes);
    final ok = await _formDialog(tr('farm_edit_field'), [
      _text(name, tr('farm_field_name'), capitalize: true),
      _text(village, tr('farm_village')),
      _text(area, tr('farm_area_opt'), decimal: true),
      _text(notes, tr('farm_notes')),
    ]);
    if (ok) {
      final areaValue = double.tryParse(area.text.trim());
      final problem = await updateField(
        _store,
        Field(id: f.id, customerId: f.customerId, name: name.text.trim(), location: f.location, village: village.text.trim(), areaAcres: areaValue, notes: notes.text.trim(), active: f.active),
      );
      _say(problem, tr('farm_field_saved'));
      await _reload();
    }
    _disposeAll([name, village, area, notes]);
  }

  Future<void> _editPerson(Worker p) async {
    final name = TextEditingController(text: p.name);
    final wage = TextEditingController(text: p.defaultWagePaise == null ? '' : (p.defaultWagePaise! / 100).toStringAsFixed(p.defaultWagePaise! % 100 == 0 ? 0 : 2));
    final heads = TextEditingController(text: '${p.headcount}');
    final ok = await _formDialog(tr('farm_edit_person'), [
      _text(name, tr('farm_name'), capitalize: true),
      _text(wage, tr('farm_usual_wage_label'), decimal: true),
      _text(heads, tr('farm_how_many'), number: true),
    ]);
    if (ok) {
      final w = double.tryParse(wage.text.trim());
      final problem = await updateEmployee(
        _store,
        Worker(id: p.id, name: name.text.trim(), defaultWagePaise: w == null ? null : (w * 100).round(), headcount: int.tryParse(heads.text.trim()) ?? 0),
      );
      _say(problem, tr('farm_person_saved'));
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
          title: Text(g == null ? tr('farm_new_group') : tr('farm_edit_group')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _text(name, tr('farm_group_name'), capitalize: true),
                const SizedBox(height: 8),
                if (_people.isEmpty) Text(tr('farm_add_people_first')),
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
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('common_cancel'))),
            FilledButton(
              onPressed: () {
                saved = true;
                Navigator.pop(ctx);
              },
              child: Text(tr('common_save')),
            ),
          ],
        ),
      ),
    );
    if (saved) {
      final problem = g == null
          ? await _addGroup(name.text, chosen.toList())
          : await updateGroup(_store, LabourGroup(id: g.id, customerId: g.customerId, name: name.text.trim(), employeeIds: chosen.toList()));
      _say(problem, tr('farm_group_saved'));
      await _reload();
    }
    _disposeAll([name]);
  }

  Future<String?> _addGroup(String name, List<String> members) async {
    if (name.trim().isEmpty) return tr('farm_enter_group_name');
    final all = await _store.groups();
    if (all.any((x) => x.name.trim().toLowerCase() == name.trim().toLowerCase())) return tr('farm_group_exists');
    // Groups are not tied to one customer here; the labour page shows every group.
    const customerId = '';
    await _store.saveGroups([...all, LabourGroup(id: 'g${DateTime.now().microsecondsSinceEpoch}', customerId: customerId, name: name.trim(), employeeIds: members)]);
    return null;
  }

  // ------------------------------------------------------------ delete

  Future<void> _deleteCustomer(Customer c) async {
    if (!await _confirm(trf('farm_del_title', {'name': c.name}), tr('farm_del_customer_body'))) return;
    _say(await deleteCustomer(_store, c.id), tr('farm_moved_bin'));
    await _reload();
  }

  Future<void> _deleteField(Field f) async {
    if (!await _confirm(trf('farm_del_title', {'name': f.name}), tr('farm_del_field_body'))) return;
    _say(await deleteField(_store, f.id), tr('farm_moved_bin'));
    await _reload();
  }

  Future<void> _deletePerson(Worker p) async {
    if (!await _confirm(trf('farm_del_title', {'name': p.name}), tr('farm_del_person_body'))) return;
    _say(await deleteEmployee(_store, p.id), tr('farm_moved_bin'));
    await _reload();
  }

  Future<void> _deleteGroup(LabourGroup g) async {
    if (!await _confirm(trf('farm_del_group_title', {'name': g.name}), tr('farm_del_group_body'))) return;
    _say(await deleteGroup(_store, g.id), tr('farm_moved_bin'));
    await _reload();
  }

  Future<void> _restore(String id) async {
    _say(await restoreFromBin(_store, id), tr('farm_restored'));
    await _reload();
  }

  Future<void> _deleteForever(String id, String label) async {
    if (!await _confirm(trf('farm_del_forever_title', {'name': label}), tr('farm_cannot_restore'))) return;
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
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('common_save'))),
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
