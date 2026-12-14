import 'package:flutter/material.dart';

import '../../core/i18n.dart';

import '../../core/agri/agri_model.dart';
import '../../core/agri/farm_manage.dart';
import '../../core/agri/farm_store_json.dart';
import '../../core/agri/labour.dart';
import '../../core/theme.dart';

class _DayRow {
  const _DayRow({required this.job, required this.dayKey, required this.date, required this.field, required this.customer});
  final LabourJob job;
  final String dayKey;
  final DateTime date;
  final String field;
  final String customer;

  Map<String, Attendance> get entries => job.job.days[dayKey] ?? const {};
}

String _dayText(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
String _rs(int paise) => '₹ ${(paise / 100).toStringAsFixed(2)}';

/// Every saved labour day, newest first. Each day can be opened to correct people, or deleted, with a reason.
class LabourHistoryView extends StatefulWidget {
  const LabourHistoryView({super.key});

  @override
  State<LabourHistoryView> createState() => _LabourHistoryViewState();
}

class _LabourHistoryViewState extends State<LabourHistoryView> {
  final _store = FarmStore();
  List<_DayRow> _rows = const [];
  List<({LabourJob job, String field})> _teams = const [];
  List<Worker> _people = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final customers = await _store.customers();
    final fields = await _store.fields();
    final jobs = await _store.labourJobs();
    final people = await _store.employees();
    final teams = [
      for (final lj in jobs)
        if (!lj.job.closed) (job: lj, field: fields.where((f) => f.id == lj.fieldId).map((f) => f.name).firstOrNull ?? '-'),
    ];
    final rows = <_DayRow>[];
    for (final lj in jobs) {
      final customer = customers.where((c) => c.id == lj.customerId).map((c) => c.name).firstOrNull ?? '-';
      final field = fields.where((f) => f.id == lj.fieldId).map((f) => f.name).firstOrNull ?? '-';
      for (final key in lj.job.days.keys) {
        if (lj.job.days[key]!.isEmpty) continue;
        rows.add(_DayRow(job: lj, dayKey: key, date: DateTime.parse(key), field: field, customer: customer));
      }
    }
    rows.sort((a, b) => b.date.compareTo(a.date));
    if (mounted) {
      setState(() {
        _rows = rows;
        _teams = teams;
        _people = people;
        _loaded = true;
      });
    }
  }

  Future<void> _open(_DayRow r) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LabourDayScreen(labourJobId: r.job.id, dayKey: r.dayKey)));
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_loaded) _teamsCard(context),
        Expanded(child: _daysList(context)),
      ],
    );
  }

  /// The team on each open field. Changing it here does not touch past days.
  Widget _teamsCard(BuildContext context) {
    final c = context.monova;
    if (_teams.isEmpty) return const SizedBox.shrink();
    return ExpansionTile(
      initiallyExpanded: false,
      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(trf('farm_teams_on_fields', {'n': _teams.length}), style: TextStyle(fontWeight: FontWeight.w800, color: c.ink)),
      children: [
        for (final t in _teams)
          Card(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            elevation: 0,
            color: c.raised,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: c.border)),
            child: ListTile(
              title: Text(t.field, style: TextStyle(fontWeight: FontWeight.w800, color: c.ink)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.job.job.workerIds.isEmpty
                        ? tr('farm_no_team_yet')
                        : t.job.job.workerIds.map((id) => _people.where((p) => p.id == id).map((p) => p.name).firstOrNull ?? tr('farm_unknown')).join(', '),
                    style: TextStyle(color: c.muted),
                  ),
                  if (t.job.job.leaderId != null && t.job.job.leaderId!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Builder(builder: (_) {
                      final leader = _people.where((p) => p.id == t.job.job.leaderId).map((p) => p.name).firstOrNull ?? tr('farm_leader');
                      final s = t.job.job.teamSummary;
                      return Text(
                        trf('farm_leader_summary', {'leader': leader, 'days': s.days, 'pd': s.personDays.toStringAsFixed(s.personDays % 1 == 0 ? 0 : 1), 'wages': _rs(s.wagesPaise), 'commission': _rs(s.commissionPaise)}),
                        style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
                      );
                    }),
                  ],
                ],
              ),
              trailing: TextButton(onPressed: () => _changeTeam(t.job), child: Text(tr('farm_change_team'))),
            ),
          ),
      ],
    );
  }

  Future<void> _changeTeam(LabourJob lj) async {
    final chosen = <String>{...lj.job.workerIds};
    final saved = await showModalBottomSheet<bool>(
      useRootNavigator: true,
      useSafeArea: true,
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('farm_who_on_team'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(tr('farm_tick_people')),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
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
                const SizedBox(height: 8),
                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('farm_save_team'))),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved != true) return;
    final problem = await setTeam(_store, labourJobId: lj.id, workerIds: chosen.toList());
    if (mounted && problem != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem)));
    await _reload();
  }

  Widget _daysList(BuildContext context) {
    final c = context.monova;
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    if (_rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(tr('farm_hist_empty'), style: TextStyle(color: c.muted, fontSize: 16), textAlign: TextAlign.center),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: _rows.length,
      itemBuilder: (_, i) {
        final r = _rows[i];
        final came = r.entries.values.where((a) => a.present).length;
        final total = r.entries.values.fold<int>(0, (s, a) => s + a.payablePaise);
        final pending = r.entries.values.where((a) => a.wagePending).length;
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          elevation: 0,
          color: c.raised,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: c.border)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _open(r),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${r.field} · ${_dayText(r.date)}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.ink)),
                        Text(r.customer, style: TextStyle(color: c.muted)),
                        const SizedBox(height: 4),
                        Text(
                          '${trf('farm_came_summary', {'n': came, 'amt': _rs(total)})}${pending > 0 ? '  ·  ${trf('farm_day_wage_pending', {'n': pending})}' : ''}${r.job.job.leaderCommissionForDay(r.dayKey) > 0 ? '  ·  ${trf('farm_day_mestri_amt', {'amt': _rs(r.job.job.leaderCommissionForDay(r.dayKey))})}' : ''}',
                          style: TextStyle(fontWeight: FontWeight.w700, color: pending > 0 ? c.expense : c.ink),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(tooltip: tr('farm_edit'), onPressed: () => _open(r), icon: const Icon(Icons.edit_outlined)),
                IconButton(tooltip: tr('farm_delete_day'), onPressed: () => _deleteDay(r), icon: Icon(Icons.delete_outline, color: c.expense)),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _deleteDay(_DayRow r) async {
    final reason = TextEditingController();
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(trf('farm_delete_day_title', {'date': _dayText(r.date)})),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(trf('farm_delete_day_body', {'field': r.field})),
              const SizedBox(height: 12),
              TextField(controller: reason, autofocus: true, decoration: InputDecoration(labelText: tr('farm_why_deleted'), errorText: error)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('farm_keep_it'))),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
              onPressed: () {
                final why = checkEditReason(reason.text);
                if (why != null) {
                  setD(() => error = why);
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: Text(tr('farm_delete_day')),
            ),
          ],
        ),
      ),
    );
    final why = reason.text;
    WidgetsBinding.instance.addPostFrameCallback((_) => reason.dispose());
    if (ok != true) return;
    var job = r.job.job;
    try {
      for (final workerId in r.entries.keys.toList()) {
        job = removeAttendance(job, date: r.date, workerId: workerId, reason: why, at: DateTime.now());
      }
    } on StateError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${e.message}')));
      return;
    } on ArgumentError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${e.message}')));
      return;
    }
    final saved = [for (final lj in await _store.labourJobs()) lj.id == r.job.id ? lj.withJob(job) : lj];
    await _store.saveLabourJobs(saved);
    await _reload();
  }
}

/// One saved labour day. Each person can be corrected or deleted; every change needs a reason.
class LabourDayScreen extends StatefulWidget {
  const LabourDayScreen({super.key, required this.labourJobId, required this.dayKey});

  final String labourJobId;
  final String dayKey;

  @override
  State<LabourDayScreen> createState() => _LabourDayScreenState();
}

class _Entry {
  _Entry({required this.workerId, required this.name, required this.original, required String wageText})
      : came = original.present,
        people = original.people,
        dayKind = original.dayFraction == 1 ? 0 : original.dayFraction == 0.5 ? 1 : 2,
        wage = TextEditingController(text: wageText),
        part = TextEditingController(text: original.dayFraction == 1 || original.dayFraction == 0.5 ? '' : '${original.dayFraction}');

  final String workerId;
  final String name;
  final Attendance original;
  bool came;
  int people;
  int dayKind;
  final TextEditingController wage;
  final TextEditingController part;

  double get fraction {
    if (dayKind == 1) return 0.5;
    if (dayKind == 2) {
      final v = double.tryParse(part.text.trim());
      return v == null || v <= 0 || v > 1 ? 1 : v;
    }
    return 1;
  }

  int? get wagePaise {
    final r = double.tryParse(wage.text.trim());
    return r == null || r < 0 ? null : (r * 100).round();
  }

  Attendance get next => Attendance(
        present: came,
        wagePaise: came ? wagePaise : null,
        additionsPaise: original.additionsPaise,
        people: people,
        dayFraction: came ? fraction : 1,
      );

  bool get changed {
    final n = next;
    return n.present != original.present || n.wagePaise != original.wagePaise || n.people != original.people || n.dayFraction != original.dayFraction;
  }

  void dispose() {
    wage.dispose();
    part.dispose();
  }
}

class _LabourDayScreenState extends State<LabourDayScreen> {
  final _store = FarmStore();
  final _reason = TextEditingController();
  LabourJob? _labour;
  String _fieldName = '';
  final List<_Entry> _entries = [];
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    for (final e in _entries) {
      e.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final jobs = await _store.labourJobs();
    final employees = await _store.employees();
    final fields = await _store.fields();
    final lj = jobs.where((j) => j.id == widget.labourJobId).firstOrNull;
    if (!mounted || lj == null) return;
    final day = lj.job.days[widget.dayKey] ?? const {};
    setState(() {
      _labour = lj;
      _fieldName = fields.where((f) => f.id == lj.fieldId).map((f) => f.name).firstOrNull ?? '';
      _entries
        ..clear()
        ..addAll([
          for (final e in day.entries)
            _Entry(
              workerId: e.key,
              name: employees.where((w) => w.id == e.key).map((w) => w.name).firstOrNull ?? tr('farm_unknown_person'),
              original: e.value,
              wageText: e.value.wagePaise == null ? '' : _rupees(e.value.wagePaise!),
            ),
        ]);
    });
  }

  String _rupees(int paise) => paise % 100 == 0 ? '${paise ~/ 100}' : (paise / 100).toStringAsFixed(2);

  DateTime get _date => DateTime.parse(widget.dayKey);

  Future<void> _saveChanges() async {
    final lj = _labour;
    if (lj == null) return;
    final changed = _entries.where((e) => e.changed).toList();
    if (changed.isEmpty) {
      setState(() => _error = tr('farm_nothing_changed'));
      return;
    }
    final why = checkEditReason(_reason.text);
    if (why != null) {
      setState(() => _error = why);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    var job = lj.job;
    try {
      for (final e in changed) {
        job = correctAttendance(job, date: _date, workerId: e.workerId, today: DateTime.now(), reason: _reason.text, at: DateTime.now(), next: e.next);
      }
    } on ArgumentError catch (err) {
      setState(() {
        _busy = false;
        _error = '${err.message}';
      });
      return;
    } on StateError catch (err) {
      setState(() {
        _busy = false;
        _error = '${err.message}';
      });
      return;
    }
    await _persist(lj.withJob(job));
  }

  Future<void> _deletePerson(_Entry e) async {
    final lj = _labour;
    if (lj == null) return;
    final why = checkEditReason(_reason.text);
    if (why != null) {
      setState(() => _error = trf('farm_type_reason_first', {'why': why}));
      return;
    }
    try {
      final job = removeAttendance(lj.job, date: _date, workerId: e.workerId, reason: _reason.text, at: DateTime.now());
      await _persist(lj.withJob(job));
    } on StateError catch (err) {
      setState(() => _error = '${err.message}');
    } on ArgumentError catch (err) {
      setState(() => _error = '${err.message}');
    }
  }

  Future<void> _persist(LabourJob updated) async {
    final all = await _store.labourJobs();
    await _store.saveLabourJobs([for (final j in all) j.id == updated.id ? updated : j]);
    if (!mounted) return;
    setState(() => _busy = false);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('farm_saved_phone'))));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Scaffold(
      appBar: AppBar(title: Text('${_fieldName.isEmpty ? tr('farm_labour_day') : _fieldName} · ${_dayText(_date)}')),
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
                  onPressed: _busy ? null : _saveChanges,
                  child: Text(_busy ? tr('farm_saving') : tr('farm_save_changes'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
      body: _labour == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                TextField(
                  controller: _reason,
                  decoration: InputDecoration(labelText: tr('farm_reason_change'), helperText: tr('farm_kept_history')),
                  onChanged: (_) => setState(() => _error = null),
                ),
                const SizedBox(height: 14),
                if (_entries.isEmpty) Text(tr('farm_no_one_day'), style: TextStyle(color: c.muted)),
                for (final e in _entries) _entryCard(e),
              ],
            ),
    );
  }

  Widget _entryCard(_Entry e) {
    final c = context.monova;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: c.raised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: c.border)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // One line per person: name, In/Out, delete. Second line only when they came: people, day type, wage.
            Row(
              children: [
                Expanded(
                  child: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.ink)),
                ),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  segments: [ButtonSegment(value: true, label: Text(tr('farm_in'))), ButtonSegment(value: false, label: Text(tr('farm_out')))],
                  selected: {e.came},
                  onSelectionChanged: (s) => setState(() => e.came = s.first),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: tr('farm_delete_entry'),
                  onPressed: () => _deletePerson(e),
                  icon: Icon(Icons.delete_outline, color: c.expense, size: 20),
                ),
              ],
            ),
            if (e.came) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: tr('farm_fewer_people'),
                    onPressed: e.people > 1 ? () => setState(() => e.people--) : null,
                    icon: const Icon(Icons.remove, size: 18),
                  ),
                  SizedBox(width: 22, child: Text('${e.people}', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: c.ink))),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: tr('farm_more_people'),
                    onPressed: e.people < 20 ? () => setState(() => e.people++) : null,
                    icon: const Icon(Icons.add, size: 18),
                  ),
                  const SizedBox(width: 4),
                  DropdownButton<int>(
                    isDense: true,
                    underline: const SizedBox.shrink(),
                    value: e.dayKind,
                    items: [
                      DropdownMenuItem(value: 0, child: Text(tr('farm_full'))),
                      DropdownMenuItem(value: 1, child: Text(tr('farm_half'))),
                      DropdownMenuItem(value: 2, child: Text(tr('farm_part'))),
                    ],
                    onChanged: (v) => setState(() => e.dayKind = v ?? 0),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: e.wage,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      textAlign: TextAlign.end,
                      decoration: InputDecoration(labelText: tr('farm_wage_rs'), isDense: true, hintText: tr('farm_pending')),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              if (e.dayKind == 2)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: TextField(
                    controller: e.part,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: tr('farm_part_of_day'), isDense: true),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
            ],
            if (e.changed)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(tr('farm_changed_note'), style: TextStyle(color: c.accentStart, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ),
    );
  }
}
