import 'package:flutter/material.dart';

import '../../core/agri/agri_model.dart';
import '../../core/agri/farm_hierarchy.dart';
import '../../core/agri/farm_store_json.dart';
import '../../core/agri/labour.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'farm_lot.dart';

String _id() => DateTime.now().microsecondsSinceEpoch.toString();
String _rs(int paise) => '₹ ${(paise / 100).toStringAsFixed(2)}';
String _day(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Step 1 of the farm: the customer directory. Tap a customer to see their fields.
class FarmHubScreen extends StatefulWidget {
  const FarmHubScreen({super.key});

  @override
  State<FarmHubScreen> createState() => _FarmHubScreenState();
}

class _FarmHubScreenState extends State<FarmHubScreen> {
  final _store = FarmStore();
  List<Customer> _customers = const [];
  List<CropPeriod> _periods = const [];
  List<Field> _fields = const [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final c = await _store.customers();
    final p = await _store.periods();
    final f = await _store.fields();
    if (mounted) {
      setState(() {
        _customers = c;
        _periods = p;
        _fields = f;
      });
    }
  }

  Future<void> _newCustomer() async {
    final saved = await showModalBottomSheet<Customer>(context: context, isScrollControlled: true, builder: (_) => const _CustomerSheet());
    if (saved == null) return;
    await _store.saveCustomers([..._customers, saved]);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Scaffold(
      appBar: AppBar(title: const Text('Customers')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newCustomer,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('New customer'),
      ),
      body: _customers.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Add your first customer. Each customer can have many fields, and each field has its own crops and labour.', textAlign: TextAlign.center, style: TextStyle(color: c.muted, height: 1.4)),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                for (final cu in _customers)
                  _customerTile(c, cu),
              ],
            ),
    );
  }

  Widget _customerTile(MonovaColors c, Customer cu) {
    final periods = _periods.where((p) => p.customerId == cu.id).toList();
    final totals = customerTotals(periods);
    final fields = _fields.where((f) => f.customerId == cu.id).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MonovaCard(
        padding: const EdgeInsets.all(16),
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerScreen(customerId: cu.id)));
          await _reload();
        },
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: c.accentStart.withValues(alpha: 0.15),
              child: Text(cu.name.isEmpty ? '?' : cu.name[0].toUpperCase(), style: TextStyle(color: c.accentStart, fontWeight: FontWeight.w800, fontSize: 18)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cu.name, style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 16)),
                  Text('${cu.village.isEmpty ? 'No village' : cu.village}  ·  $fields field(s)  ·  ${totals.lots} lot(s)', style: TextStyle(color: c.muted, fontSize: 12)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(_rs(totals.duePaise), style: TextStyle(color: totals.duePaise > 0 ? c.expense : c.income, fontWeight: FontWeight.w800)),
                Text('due', style: TextStyle(color: c.muted, fontSize: 11)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerSheet extends StatefulWidget {
  const _CustomerSheet();


  @override
  State<_CustomerSheet> createState() => _CustomerSheetState();
}

class _CustomerSheetState extends State<_CustomerSheet> {
  late final _name = TextEditingController();
  late final _mobile = TextEditingController();
  late final _village = TextEditingController();
  late final _notes = TextEditingController();
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _mobile, _village, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final candidate = Customer(id: _id(), name: _name.text.trim(), mobile: _mobile.text.trim(), village: _village.text.trim(), notes: _notes.text.trim());
    final problem = checkCustomer(candidate);
    if (problem != null) return setState(() => _error = problem);
    Navigator.of(context).pop(candidate);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('New customer', style: TextStyle(color: c.ink, fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            TextField(controller: _name, autofocus: true, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.person_outline_rounded))),
            const SizedBox(height: 10),
            TextField(controller: _mobile, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile number', prefixIcon: Icon(Icons.phone_outlined))),
            const SizedBox(height: 10),
            TextField(controller: _village, decoration: const InputDecoration(labelText: 'Village or address', prefixIcon: Icon(Icons.location_on_outlined))),
            const SizedBox(height: 10),
            TextField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes (optional)')),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: c.expense)),
            ],
            const SizedBox(height: 14),
            FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)), onPressed: _save, child: const Text('Save customer')),
          ],
        ),
      ),
    );
  }
}

/// Step 2: one customer. Their fields, with totals. Tap a field to open it.
class CustomerScreen extends StatefulWidget {
  const CustomerScreen({super.key, required this.customerId});

  final String customerId;

  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> {
  final _store = FarmStore();
  Customer? _customer;
  List<Field> _fields = const [];
  List<CropPeriod> _periods = const [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final cu = (await _store.customers()).where((c) => c.id == widget.customerId).firstOrNull;
    final f = (await _store.fields()).where((x) => x.customerId == widget.customerId).toList();
    final p = (await _store.periods()).where((x) => x.customerId == widget.customerId).toList();
    if (mounted) {
      setState(() {
        _customer = cu;
        _fields = f;
        _periods = p;
      });
    }
  }

  Future<void> _addField() async {
    final name = TextEditingController();
    final location = TextEditingController();
    final area = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New field'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Field name, for example Backside Field')),
              const SizedBox(height: 8),
              TextField(controller: location, decoration: const InputDecoration(labelText: 'Location (optional)')),
              const SizedBox(height: 8),
              TextField(controller: area, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Area in acres (optional)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    final field = Field(
      id: _id(),
      customerId: widget.customerId,
      name: name.text.trim(),
      location: location.text.trim(),
      village: _customer?.village ?? '',
      areaAcres: double.tryParse(area.text.trim()),
    );
    final all = await _store.fields();
    await _store.saveFields([...all, field]);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final cu = _customer;
    if (cu == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final totals = customerTotals(_periods);
    return Scaffold(
      appBar: AppBar(title: Text(cu.name)),
      floatingActionButton: FloatingActionButton.extended(onPressed: _addField, icon: const Icon(Icons.add_location_alt_outlined), label: const Text('Add a field')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          MonovaCard(
            gradient: c.hero,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cu.village.isEmpty ? cu.name : '${cu.name}, ${cu.village}', style: TextStyle(color: c.onAccent, fontWeight: FontWeight.w800, fontSize: 18)),
                if (cu.mobile.isNotEmpty) Text(cu.mobile, style: TextStyle(color: c.onAccent.withValues(alpha: 0.85))),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _stat(c, '${_fields.length}', 'fields'),
                    _stat(c, '${totals.lots}', 'lots'),
                    _stat(c, _rs(totals.valuePaise), 'value'),
                    _stat(c, _rs(totals.duePaise), 'due'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text('Fields', style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 8),
          if (_fields.isEmpty) Text('No fields yet. Add the first one below.', style: TextStyle(color: c.muted)),
          for (final f in _fields)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: MonovaCard(
                padding: const EdgeInsets.all(14),
                onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => FieldScreen(customerId: cu.id, fieldId: f.id)));
                  await _reload();
                },
                child: Row(
                  children: [
                    Icon(Icons.grass_rounded, color: c.accentStart, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(f.name, style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
                          Text(
                            '${f.location.isEmpty ? 'No location' : f.location}${f.areaAcres == null ? '' : '  ·  ${f.areaAcres} acres'}  ·  ${_periods.where((p) => p.fieldId == f.id).length} crop period(s)',
                            style: TextStyle(color: c.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: c.muted),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _stat(MonovaColors c, String value, String label) => Expanded(
        child: Column(
          children: [
            Text(value, style: TextStyle(color: c.onAccent, fontWeight: FontWeight.w800, fontSize: 15)),
            Text(label, style: TextStyle(color: c.onAccent.withValues(alpha: 0.85), fontSize: 11)),
          ],
        ),
      );
}

/// Step 3: one field. Crop periods (each opens its lots) and labour work on this field.
class FieldScreen extends StatefulWidget {
  const FieldScreen({super.key, required this.customerId, required this.fieldId});

  final String customerId;
  final String fieldId;

  @override
  State<FieldScreen> createState() => _FieldScreenState();
}

class _FieldScreenState extends State<FieldScreen> {
  final _store = FarmStore();
  Field? _field;
  List<CropPeriod> _periods = const [];
  List<LabourJob> _labourJobs = const [];
  List<LabourGroup> _groups = const [];
  List<Worker> _employees = const [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final f = (await _store.fields()).where((x) => x.id == widget.fieldId).firstOrNull;
    final p = (await _store.periods()).where((x) => x.fieldId == widget.fieldId).toList();
    final l = (await _store.labourJobs()).where((x) => x.fieldId == widget.fieldId).toList();
    final g = (await _store.groups()).where((x) => x.customerId == widget.customerId).toList();
    final e = await _store.employees();
    if (mounted) {
      setState(() {
        _field = f;
        _periods = p;
        _labourJobs = l;
        _groups = g;
        _employees = e;
      });
    }
  }

  Future<void> _newPeriod() async {
    final saved = await showModalBottomSheet<CropPeriod>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PeriodSheet(customerId: widget.customerId, fieldId: widget.fieldId),
    );
    if (saved == null) return;
    await _store.savePeriods([...await _store.periods(), saved]);
    await _reload();
  }

  Future<void> _newGroup() async {
    final name = TextEditingController();
    final chosen = <String>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('New labour group'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: name, decoration: const InputDecoration(labelText: 'Group name, for example Ravi team')),
                const SizedBox(height: 8),
                if (_employees.isEmpty) const Text('Add employees first from the Employees list below.'),
                for (final e in _employees)
                  CheckboxListTile(
                    value: chosen.contains(e.id),
                    title: Text(e.name),
                    onChanged: (v) => setD(() => v == true ? chosen.add(e.id) : chosen.remove(e.id)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save group')),
          ],
        ),
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    final group = LabourGroup(id: _id(), customerId: widget.customerId, name: name.text.trim(), employeeIds: chosen.toList());
    await _store.saveGroups([...await _store.groups(), group]);
    await _reload();
  }

  Future<void> _newEmployee() async {
    final name = TextEditingController();
    final wage = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New employee'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 8),
            TextField(controller: wage, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Daily wage (optional)', prefixText: '₹ ')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    final rupees = double.tryParse(wage.text.trim());
    final emp = Worker(id: _id(), name: name.text.trim(), defaultWagePaise: rupees == null ? null : (rupees * 100).round());
    await _store.saveEmployees([..._employees, emp]);
    await _reload();
  }

  Future<void> _newLabourJob() async {
    if (_groups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Create a labour group first.')));
      return;
    }
    final title = TextEditingController();
    LabourGroup group = _groups.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Start labour work'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: title, decoration: const InputDecoration(labelText: 'Work, for example Paddy harvest')),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  for (final g in _groups)
                    ChoiceChip(label: Text(g.name), selected: g.id == group.id, onSelected: (_) => setD(() => group = g)),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Start')),
          ],
        ),
      ),
    );
    if (ok != true || title.text.trim().isEmpty) return;
    final job = addGroupToJob(Job(id: _id(), title: title.text.trim(), workerIds: const []), group);
    final lj = LabourJob(id: _id(), customerId: widget.customerId, fieldId: widget.fieldId, groupId: group.id, job: job);
    await _store.saveLabourJobs([...await _store.labourJobs(), lj]);
    await _reload();
  }

  Future<void> _openLabour(LabourJob lj) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LabourJobScreen(labourJobId: lj.id, employees: _employees)));
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final f = _field;
    if (f == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(f.name),
          bottom: const TabBar(tabs: [Tab(text: 'Crops and lots'), Tab(text: 'Labour')]),
        ),
        body: TabBarView(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                if (_periods.isEmpty) Text('No crop periods yet. Start one for each harvest on this field.', style: TextStyle(color: c.muted)),
                for (final p in _periods)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: MonovaCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PeriodScreen(periodId: p.id)));
                        await _reload();
                      },
                      child: Row(
                        children: [
                          Icon(Icons.agriculture_rounded, color: c.accentStart),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${p.crop}${p.variety.isEmpty ? '' : ' (${p.variety})'}', style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
                                Text('${_day(p.startDate)} to ${p.endDate == null ? 'open' : _day(p.endDate!)}  ·  ${p.lots.length} lot(s)', style: TextStyle(color: c.muted, fontSize: 12)),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: c.muted),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                Text('Labour groups', style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                if (_groups.isEmpty) Text('No groups yet.', style: TextStyle(color: c.muted)),
                Wrap(spacing: 8, runSpacing: 8, children: [for (final g in _groups) Chip(avatar: const Icon(Icons.groups_2_outlined, size: 18), label: Text('${g.name} (${g.employeeIds.length})'))]),
                const SizedBox(height: 14),
                Text('Work on this field', style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                if (_labourJobs.isEmpty) Text('No labour work yet.', style: TextStyle(color: c.muted)),
                for (final lj in _labourJobs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: MonovaCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () => _openLabour(lj),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(lj.job.title, style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
                          Text('Actual days ${lj.job.actualDays}  ·  ${_rs(lj.job.confirmedPaise)}  ·  ${lj.job.pendingWageCount} wage(s) pending', style: TextStyle(color: c.muted, fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        floatingActionButton: Builder(
          builder: (ctx) {
            final tab = DefaultTabController.of(ctx).index;
            return Wrap(
              direction: Axis.vertical,
              spacing: 10,
              children: tab == 0
                  ? [FloatingActionButton.extended(onPressed: _newPeriod, icon: const Icon(Icons.add), label: const Text('New crop period'))]
                  : [
                      FloatingActionButton.extended(heroTag: 'emp', onPressed: _newEmployee, icon: const Icon(Icons.person_add_alt_1_rounded), label: const Text('Employee')),
                      FloatingActionButton.extended(heroTag: 'grp', onPressed: _newGroup, icon: const Icon(Icons.groups_2_outlined), label: const Text('Group')),
                      FloatingActionButton.extended(heroTag: 'job', onPressed: _newLabourJob, icon: const Icon(Icons.work_outline_rounded), label: const Text('Start work')),
                    ],
            );
          },
        ),
      ),
    );
  }
}

/// Crop period entry: crop, variety, dates. Dates are picked on a calendar and can be changed later.
class _PeriodSheet extends StatefulWidget {
  const _PeriodSheet({required this.customerId, required this.fieldId});

  final String customerId;
  final String fieldId;

  @override
  State<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends State<_PeriodSheet> {
  static const _crops = ['Paddy', 'Maize', 'Cotton', 'Groundnut', 'Chilli', 'Other'];
  String _crop = 'Paddy';
  final _variety = TextEditingController();
  DateTime _start = DateTime.now();
  DateTime? _end;
  DateTime? _harvest;
  String? _error;

  @override
  void dispose() {
    _variety.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime initial) => showDatePicker(context: context, initialDate: initial, firstDate: DateTime(2020), lastDate: DateTime(2035));

  void _save() {
    final problem = checkPeriodDates(start: _start, end: _end, harvest: _harvest);
    if (problem != null) return setState(() => _error = problem);
    Navigator.of(context).pop(CropPeriod(
      id: _id(),
      customerId: widget.customerId,
      fieldId: widget.fieldId,
      crop: _crop,
      variety: _variety.text.trim(),
      startDate: _start,
      endDate: _end,
      harvestDate: _harvest,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('New crop period', style: TextStyle(color: c.ink, fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Text('Crop', style: TextStyle(color: c.muted, fontSize: 12)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final cr in _crops) ChoiceChip(label: Text(cr), selected: _crop == cr, onSelected: (_) => setState(() => _crop = cr))],
            ),
            const SizedBox(height: 12),
            TextField(controller: _variety, decoration: const InputDecoration(labelText: 'Variety (optional)')),
            const SizedBox(height: 12),
            _dateTile(c, 'Start date', _day(_start), () async {
              final d = await _pick(_start);
              if (d != null) setState(() => _start = d);
            }),
            _dateTile(c, 'Harvest date (optional)', _harvest == null ? 'Not set' : _day(_harvest!), () async {
              final d = await _pick(_harvest ?? _start);
              if (d != null) setState(() => _harvest = d);
            }),
            _dateTile(c, 'End date (optional)', _end == null ? 'Not set' : _day(_end!), () async {
              final d = await _pick(_end ?? _start);
              if (d != null) setState(() => _end = d);
            }),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: c.expense)),
            ],
            const SizedBox(height: 12),
            FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)), onPressed: _save, child: const Text('Save crop period')),
          ],
        ),
      ),
    );
  }

  Widget _dateTile(MonovaColors c, String label, String value, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: c.glassFill, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
            child: Row(
              children: [
                Icon(Icons.event_rounded, color: c.accentStart),
                const SizedBox(width: 10),
                Expanded(child: Text(label, style: TextStyle(color: c.muted))),
                Text(value, style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      );
}

/// Labour job for one day at a time: tap each employee to mark present, and optionally enter that day's wage.
class LabourJobScreen extends StatefulWidget {
  const LabourJobScreen({super.key, required this.labourJobId, required this.employees});

  final String labourJobId;
  final List<Worker> employees;

  @override
  State<LabourJobScreen> createState() => _LabourJobScreenState();
}

class _LabourJobScreenState extends State<LabourJobScreen> {
  final _store = FarmStore();
  LabourJob? _lj;
  DateTime _date = DateTime.now();
  final _present = <String>{};
  final _wages = <String, TextEditingController>{};
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _wages.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final lj = (await _store.labourJobs()).where((x) => x.id == widget.labourJobId).firstOrNull;
    if (mounted) setState(() => _lj = lj);
  }

  String _name(String id) => widget.employees.where((e) => e.id == id).map((e) => e.name).firstOrNull ?? id;

  Future<void> _saveDay() async {
    final lj = _lj;
    if (lj == null) return;
    final today = DateTime.now();
    try {
      var job = lj.job;
      for (final id in job.workerIds) {
        final isPresent = _present.contains(id);
        final rupees = double.tryParse((_wages[id]?.text ?? '').trim());
        job = recordAttendance(job, date: _date, workerId: id, today: today, present: isPresent, wagePaise: isPresent && rupees != null ? (rupees * 100).round() : null);
      }
      final all = await _store.labourJobs();
      await _store.saveLabourJobs([for (final x in all) x.id == lj.id ? x.withJob(job) : x]);
      _present.clear();
      await _load();
      if (mounted) setState(() => _error = null);
    } on ArgumentError catch (e) {
      setState(() => _error = e.message.toString());
    } on StateError catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final lj = _lj;
    if (lj == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final job = lj.job;
    return Scaffold(
      appBar: AppBar(title: Text(job.title)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: job.closed ? null : _saveDay,
            child: Text('Save the day (${_day(_date)})'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(child: Text('Actual days ${job.actualDays}  ·  confirmed ${_rs(job.confirmedPaise)}  ·  ${job.pendingWageCount} pending', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700))),
              ],
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () async {
              final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime.now());
              if (d != null) setState(() => _date = d);
            },
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: c.glassFill, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
              child: Row(children: [Icon(Icons.event_rounded, color: c.accentStart), const SizedBox(width: 10), Text('Day: ${_day(_date)} (tap to change)', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700))]),
            ),
          ),
          const SizedBox(height: 12),
          if (job.workerIds.isEmpty) Text('No one is on this job yet. Add a group on the Labour tab.', style: TextStyle(color: c.muted)),
          for (final id in job.workerIds)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: MonovaCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(_name(id), style: TextStyle(color: c.ink, fontWeight: FontWeight.w800))),
                        FilterChip(
                          label: Text(_present.contains(id) ? 'Present' : 'Absent'),
                          selected: _present.contains(id),
                          onSelected: (on) => setState(() => on ? _present.add(id) : _present.remove(id)),
                        ),
                      ],
                    ),
                    if (_present.contains(id))
                      TextField(
                        controller: _wages.putIfAbsent(id, () => TextEditingController()),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Wage for this day (optional, leave blank for pending)', prefixText: '₹ '),
                      ),
                  ],
                ),
              ),
            ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.expense)),
        ],
      ),
    );
  }
}
