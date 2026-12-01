import 'package:flutter/material.dart';

import 'package:printing/printing.dart';

import '../../core/agri/agri_model.dart';
import '../../core/agri/agri_report.dart';
import '../../core/agri/agri_store.dart';
import '../../core/agri/farm_text_reader.dart';
import '../../core/bill_scanner.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Crops, workers and daily labour jobs. Money is kept on this phone; every change to a record keeps its history.
class FarmScreen extends StatefulWidget {
  const FarmScreen({super.key});

  @override
  State<FarmScreen> createState() => _FarmScreenState();
}

class _FarmScreenState extends State<FarmScreen> {
  final _store = AgriStore();
  List<CropLot> _lots = const [];
  List<Worker> _workers = const [];
  List<Job> _jobs = const [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final lots = await _store.loadLots();
    final workers = await _store.loadWorkers();
    final jobs = await _store.loadJobs();
    if (!mounted) return;
    setState(() {
      _lots = lots;
      _workers = workers;
      _jobs = jobs;
    });
  }

  String _rupees(int paise) => '₹${(paise / 100).toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Farm and labour'),
          bottom: const TabBar(tabs: [Tab(text: 'Crops'), Tab(text: 'Workers'), Tab(text: 'Jobs')]),
        ),
        body: TabBarView(
          children: [
            _cropsTab(c),
            _workersTab(c),
            _jobsTab(c),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- crops

  Widget _cropsTab(MonovaColors c) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(onPressed: () => _openLotForm(null), icon: const Icon(Icons.add), label: const Text('Add a crop lot')),
          const SizedBox(height: 12),
          if (_lots.isEmpty) Text('No crop lots yet.', style: TextStyle(color: c.muted)),
          for (final l in _lots)
            MonovaCard(
              padding: const EdgeInsets.all(14),
              onTap: () => _openLotForm(l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.crop, style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 6),
                  Text('Gross ${l.grossKg.toStringAsFixed(1)} kg  →  deduction ${l.deductionTotalKg.toStringAsFixed(1)} kg  →  net ${l.netKg.toStringAsFixed(1)} kg', style: TextStyle(color: c.ink)),
                  const SizedBox(height: 4),
                  Text(
                    l.valuePaise == null ? 'Value: pending (rate not entered)' : 'Value: ${_rupees(l.valuePaise!)}',
                    style: TextStyle(color: c.muted),
                  ),
                  Text('Method: ${deductionLabel(l.deduction.method)}  ·  ${l.edits.length} change(s) recorded', style: TextStyle(color: c.muted, fontSize: 12)),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(onPressed: () => _shareLot(l), icon: const Icon(Icons.picture_as_pdf_rounded), label: const Text('Share report')),
                  ),
                ],
              ),
            ),
        ],
      );

  Future<void> _shareLot(CropLot l) async {
    final bytes = await buildLotReportPdf(l, date: DateTime.now());
    await Printing.sharePdf(bytes: bytes, filename: 'crop-lot-report.pdf');
  }

  Future<void> _openLotForm(CropLot? existing) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => _LotForm(existing: existing)));
    if (saved == true) await _reload();
  }

  // ---------------------------------------------------------------- workers

  Widget _workersTab(MonovaColors c) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(onPressed: _addWorker, icon: const Icon(Icons.person_add_alt_1_rounded), label: const Text('Add a worker')),
          const SizedBox(height: 12),
          Text('A wage is optional here. You can enter it later, day by day.', style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 10),
          if (_workers.isEmpty) Text('No workers yet.', style: TextStyle(color: c.muted)),
          for (final w in _workers)
            MonovaCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.person_outline_rounded, color: c.accentStart),
                  const SizedBox(width: 10),
                  Expanded(child: Text(w.name, style: TextStyle(color: c.ink, fontWeight: FontWeight.w700))),
                  Text(w.defaultWagePaise == null ? 'No default wage' : '${_rupees(w.defaultWagePaise!)} a day', style: TextStyle(color: c.muted)),
                ],
              ),
            ),
        ],
      );

  Future<void> _addWorker() async {
    final name = TextEditingController();
    final wage = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New worker'),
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
    final worker = Worker(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.text.trim(),
      defaultWagePaise: rupees == null ? null : (rupees * 100).round(),
    );
    await _store.saveWorkers([..._workers, worker]);
    await _reload();
  }

  // ---------------------------------------------------------------- jobs

  Widget _jobsTab(MonovaColors c) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(onPressed: _addJob, icon: const Icon(Icons.work_outline_rounded), label: const Text('Start a job')),
          const SizedBox(height: 12),
          Text('Expected days are optional. Actual days come from the attendance you record.', style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 10),
          if (_jobs.isEmpty) Text('No jobs yet.', style: TextStyle(color: c.muted)),
          for (final j in _jobs)
            MonovaCard(
              padding: const EdgeInsets.all(14),
              onTap: () => _openJob(j),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(j.title, style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 16))),
                      Chip(label: Text(j.closed ? 'Closed' : 'Open')),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Actual days ${j.actualDays}${j.expectedDays == null ? '' : ' (expected ${j.expectedDays})'}  ·  confirmed ${_rupees(j.confirmedPaise)}'
                    '${j.pendingWageCount > 0 ? '  ·  ${j.pendingWageCount} wage(s) pending' : ''}',
                    style: TextStyle(color: c.ink),
                  ),
                ],
              ),
            ),
        ],
      );

  Future<void> _addJob() async {
    final title = TextEditingController();
    final expected = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New job'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: title, decoration: const InputDecoration(labelText: 'Job, for example: Paddy harvest')),
            const SizedBox(height: 8),
            TextField(controller: expected, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Expected days (optional)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true || title.text.trim().isEmpty) return;
    final job = Job(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title.text.trim(),
      expectedDays: int.tryParse(expected.text.trim()),
    );
    await _store.saveJobs([..._jobs, job]);
    await _reload();
  }

  Future<void> _openJob(Job j) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => _JobPage(job: j, workers: _workers),
    ));
    if (changed == true) await _reload();
  }
}

// ---------------------------------------------------------------- crop lot form

class _LotForm extends StatefulWidget {
  const _LotForm({this.existing});

  final CropLot? existing;

  @override
  State<_LotForm> createState() => _LotFormState();
}

class _LotFormState extends State<_LotForm> {
  final _crop = TextEditingController();
  final _gross = TextEditingController();
  final _rate = TextEditingController();
  final _note = TextEditingController();
  final _bags = TextEditingController();
  final _bagWeight = TextEditingController();
  final _kgPer100 = TextEditingController();
  final _manual = TextEditingController();
  final _reason = TextEditingController();
  DeductionMethod _method = DeductionMethod.none;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _crop.text = e.crop;
      _gross.text = e.grossKg.toString();
      _rate.text = e.ratePerKgPaise == null ? '' : (e.ratePerKgPaise! / 100).toString();
      _method = e.deduction.method;
      _bags.text = e.deduction.bags == 0 ? '' : '${e.deduction.bags}';
      _bagWeight.text = e.deduction.bagWeightKg == 0 ? '' : '${e.deduction.bagWeightKg}';
      _kgPer100.text = e.deduction.kgPer100 == 0 ? '' : '${e.deduction.kgPer100}';
      _manual.text = e.deduction.manualKg == 0 ? '' : '${e.deduction.manualKg}';
    }
  }

  @override
  void dispose() {
    for (final c in [_crop, _gross, _rate, _note, _bags, _bagWeight, _kgPer100, _manual, _reason]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _d(TextEditingController c) => double.tryParse(c.text.trim());

  DeductionSetting get _setting => DeductionSetting(
        method: _method,
        bags: int.tryParse(_bags.text.trim()) ?? 0,
        bagWeightKg: _d(_bagWeight) ?? 0,
        kgPer100: _d(_kgPer100) ?? 0,
        manualKg: _d(_manual) ?? 0,
      );

  /// Fills the form from a typed or pasted note. Only labelled values are taken.
  void _fillFromNote() {
    final f = parseFarmText(_note.text);
    if (f.isEmpty) {
      setState(() => _error = 'No labelled numbers found. Try: gross 1000 kg, 20 bags, bag weight 0.5 kg, rate 25.');
      return;
    }
    setState(() {
      _error = null;
      if (f.grossKg != null) _gross.text = '${f.grossKg}';
      if (f.ratePerKg != null) _rate.text = '${f.ratePerKg}';
      if (f.bags != null) _bags.text = '${f.bags}';
      if (f.bagWeightKg != null) _bagWeight.text = '${f.bagWeightKg}';
      if (f.kgPer100 != null) _kgPer100.text = '${f.kgPer100}';
      if (f.manualKg != null) _manual.text = '${f.manualKg}';
      // Only one method is ever chosen automatically: the first clearly labelled one.
      if (f.kgPer100 != null) {
        _method = DeductionMethod.per100Kg;
      } else if (f.bagWeightKg != null || f.bags != null) {
        _method = DeductionMethod.perBag;
      } else if (f.manualKg != null) {
        _method = DeductionMethod.manual;
      }
    });
  }

  /// Reads a photo of a weighbridge slip or a note, puts the text in the note box, and fills the form from it.
  Future<void> _readPhoto() async {
    try {
      final text = await readPhotoText(camera: false);
      setState(() => _note.text = text);
      _fillFromNote();
    } on BillScanException catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _save() async {
    final gross = _d(_gross);
    if (gross == null) return setState(() => _error = 'Enter the gross weight in kg.');
    if (_crop.text.trim().isEmpty) return setState(() => _error = 'Enter the crop name.');
    final rupees = _d(_rate);
    final rate = rupees == null ? null : (rupees * 100).round();
    final setting = _setting;
    final problem = checkDeduction(setting, gross);
    if (problem != null) return setState(() => _error = problem);
    final existing = widget.existing;
    try {
      final lot = existing == null
          ? CropLot(id: DateTime.now().microsecondsSinceEpoch.toString(), crop: _crop.text.trim(), grossKg: gross, deduction: setting, ratePerKgPaise: rate)
          : editLot(existing, deduction: setting, grossKg: gross, ratePerKgPaise: rate, reason: _reason.text, at: DateTime.now());
      final all = await AgriStore().loadLots();
      final next = existing == null ? [...all, lot] : [for (final l in all) l.id == lot.id ? lot : l];
      await AgriStore().saveLots(next);
      if (mounted) Navigator.of(context).pop(true);
    } on ArgumentError catch (e) {
      setState(() => _error = e.message.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final gross = _d(_gross) ?? 0;
    final deduction = gross > 0 ? deductionKg(_setting, gross) : 0.0;
    final net = gross - deduction;
    final rupees = _d(_rate);
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'New crop lot' : 'Edit crop lot')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _save,
            child: Text(widget.existing == null ? 'Save crop lot' : 'Save change'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Fill from a note (optional)', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(controller: _note, maxLines: 2, decoration: const InputDecoration(hintText: 'gross 1000 kg, 20 bags, bag weight 0.5 kg, rate 25')),
                const SizedBox(height: 8),
                OutlinedButton(onPressed: _fillFromNote, child: const Text('Fill the form')),
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: _readPhoto, icon: const Icon(Icons.photo_camera_outlined), label: const Text('Read from a photo')),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(controller: _crop, decoration: const InputDecoration(labelText: 'Crop, for example: Paddy')),
          const SizedBox(height: 10),
          TextField(
            controller: _gross,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Gross weight', suffixText: 'kg'),
          ),
          const SizedBox(height: 14),
          Text('Weight deduction (tharam)', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in DeductionMethod.values)
                ChoiceChip(
                  label: Text(deductionLabel(m)),
                  selected: _method == m,
                  onSelected: (_) => setState(() => _method = m),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_method == DeductionMethod.perBag) ...[
            TextField(controller: _bags, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Number of bags')),
            const SizedBox(height: 8),
            TextField(controller: _bagWeight, keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Empty bag weight', suffixText: 'kg')),
          ],
          if (_method == DeductionMethod.per100Kg)
            TextField(controller: _kgPer100, keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Deduction for every 100 kg', suffixText: 'kg')),
          if (_method == DeductionMethod.manual)
            TextField(controller: _manual, keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Total deduction', suffixText: 'kg')),
          const SizedBox(height: 14),
          TextField(
            controller: _rate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Rate per kg (optional)', prefixText: '₹ '),
          ),
          const SizedBox(height: 14),
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _row(c, 'Gross', '${gross.toStringAsFixed(2)} kg'),
                _row(c, 'Deduction', '${deduction.toStringAsFixed(2)} kg'),
                _row(c, 'Net', '${net.toStringAsFixed(2)} kg'),
                _row(c, 'Value', rupees == null ? 'Pending (rate not entered)' : '₹ ${(net * rupees).toStringAsFixed(2)}'),
              ],
            ),
          ),
          if (widget.existing != null) ...[
            const SizedBox(height: 12),
            TextField(controller: _reason, decoration: const InputDecoration(labelText: 'Why are you changing this? (required)')),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: c.expense, fontWeight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }

  Widget _row(MonovaColors c, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(label, style: TextStyle(color: c.muted))),
            Text(value, style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
          ],
        ),
      );
}

// ---------------------------------------------------------------- job page

class _JobPage extends StatefulWidget {
  const _JobPage({required this.job, required this.workers});

  final Job job;
  final List<Worker> workers;

  @override
  State<_JobPage> createState() => _JobPageState();
}

class _JobPageState extends State<_JobPage> {
  late Job _job = widget.job;
  final _store = AgriStore();
  final _reason = TextEditingController();
  String? _error;
  bool _changed = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _persist(Job next) async {
    final all = await _store.loadJobs();
    await _store.saveJobs([for (final j in all) j.id == next.id ? next : j]);
    setState(() {
      _job = next;
      _changed = true;
      _error = null;
    });
  }

  Future<void> _addWorkers() async {
    final chosen = <String>{..._job.workerIds};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Who works on this job?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.workers.isEmpty) const Text('Add workers on the Workers tab first.'),
              for (final w in widget.workers)
                CheckboxListTile(
                  value: chosen.contains(w.id),
                  title: Text(w.name),
                  onChanged: (v) => setD(() => v == true ? chosen.add(w.id) : chosen.remove(w.id)),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    var next = _job;
    for (final id in chosen) {
      next = addWorkerToJob(next, id);
    }
    await _persist(next);
  }

  Future<void> _addDay() async {
    final today = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: today, firstDate: DateTime(today.year - 2), lastDate: today);
    if (picked == null || !mounted) return;
    final present = <String>{};
    final wages = <String, TextEditingController>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('Attendance for ${picked.day}/${picked.month}/${picked.year}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final id in _job.workerIds)
                  Builder(builder: (_) {
                    final w = widget.workers.firstWhere((x) => x.id == id, orElse: () => Worker(id: id, name: id));
                    final ctrl = wages.putIfAbsent(id, () => TextEditingController());
                    return Column(
                      children: [
                        CheckboxListTile(
                          value: present.contains(id),
                          title: Text(w.name),
                          onChanged: (v) => setD(() => v == true ? present.add(id) : present.remove(id)),
                        ),
                        if (present.contains(id))
                          TextField(
                            controller: ctrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Wage for this day (optional)', prefixText: '₹ '),
                          ),
                      ],
                    );
                  }),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save day')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    var next = _job;
    try {
      for (final id in _job.workerIds) {
        final isPresent = present.contains(id);
        final rupees = double.tryParse((wages[id]?.text ?? '').trim());
        next = recordAttendance(
          next,
          date: picked,
          workerId: id,
          today: today,
          present: isPresent,
          wagePaise: isPresent && rupees != null ? (rupees * 100).round() : null,
        );
      }
      await _persist(next);
    } on ArgumentError catch (e) {
      setState(() => _error = e.message.toString());
    }
  }

  Future<void> _settlementPdf() async {
    final names = {for (final w in widget.workers) w.id: w.name};
    final bytes = await buildJobSettlementPdf(_job, names, date: DateTime.now());
    await Printing.sharePdf(bytes: bytes, filename: 'job-settlement.pdf');
  }

  Future<void> _close() async {
    try {
      final end = DateTime.now();
      await _persist(closeJob(_job, endDate: DateTime(end.year, end.month, end.day), today: end));
    } on ArgumentError catch (e) {
      setState(() => _error = e.message.toString());
    }
  }

  Future<void> _reopen() async {
    _reason.clear();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reopen this job'),
        content: TextField(controller: _reason, decoration: const InputDecoration(labelText: 'Why do you need to reopen it?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reopen')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _persist(reopenJob(_job, reason: _reason.text, at: DateTime.now()));
    } on ArgumentError catch (e) {
      setState(() => _error = e.message.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final s = jobSettlement(_job);
    final names = {for (final w in widget.workers) w.id: w.name};
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _changed) Navigator.of(context).pop(true);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_job.title)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            MonovaCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Actual days: ${_job.actualDays}${_job.expectedDays == null ? '' : '  (expected ${_job.expectedDays})'}', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
                  Text('Confirmed wages: ₹ ${(s.confirmedPaise / 100).toStringAsFixed(2)}', style: TextStyle(color: c.ink)),
                  Text('Pending wages (not counted): ${s.pendingWages} day(s)', style: TextStyle(color: c.muted)),
                  Text('Status: ${_job.closed ? 'Closed' : 'Open'}', style: TextStyle(color: c.muted)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(onPressed: _job.closed ? null : _addWorkers, icon: const Icon(Icons.group_add_outlined), label: const Text('Add workers')),
                FilledButton.icon(onPressed: _job.closed ? null : _addDay, icon: const Icon(Icons.event_available_rounded), label: const Text('Record a day')),
                OutlinedButton.icon(onPressed: _settlementPdf, icon: const Icon(Icons.picture_as_pdf_rounded), label: const Text('Settlement PDF')),
                if (!_job.closed) OutlinedButton(onPressed: _close, child: const Text('Close the job')),
                if (_job.closed) OutlinedButton(onPressed: _reopen, child: const Text('Reopen (with reason)')),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: c.expense, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 16),
            Text('Days', style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 6),
            if (_job.days.isEmpty) Text('No days recorded yet.', style: TextStyle(color: c.muted)),
            for (final day in (_job.days.entries.toList()..sort((a, b) => b.key.compareTo(a.key))))
              MonovaCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(day.key, style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
                    for (final w in day.value.entries)
                      Text(
                        '${names[w.key] ?? w.key}: ${w.value.present ? (w.value.wagePaise == null ? 'present, wage pending' : '₹ ${(w.value.wagePaise! / 100).toStringAsFixed(2)}') : 'absent'}',
                        style: TextStyle(color: c.muted),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
