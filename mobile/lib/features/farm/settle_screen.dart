import 'package:flutter/material.dart';

import '../../core/i18n.dart';

import '../../core/agri/agri_model.dart';
import '../../core/agri/farm_hierarchy.dart';
import '../../core/agri/farm_store_json.dart';
import '../../core/agri/labour.dart';
import '../../core/theme.dart';

String _dayText(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
String _rs(int paise) => '₹ ${(paise / 100).toStringAsFixed(2)}';

/// Settle bills: for each customer, every field's labour bill, what each person has earned, what has been paid,
/// and what is still owed. Pay people here, and close a bill once nothing is owed or pending.
class SettleScreen extends StatefulWidget {
  const SettleScreen({super.key});

  @override
  State<SettleScreen> createState() => _SettleScreenState();
}

class _SettleScreenState extends State<SettleScreen> {
  final _store = FarmStore();
  List<Customer> _customers = const [];
  List<Field> _fields = const [];
  List<Worker> _people = const [];
  List<LabourJob> _jobs = const [];
  String? _customerId;
  String? _error;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final customers = await _store.customers();
    final fields = await _store.fields();
    final people = await _store.employees();
    final jobs = await _store.labourJobs();
    if (!mounted) return;
    setState(() {
      _customers = customers;
      _fields = fields;
      _people = people;
      _jobs = jobs;
      _loaded = true;
      final withJobs = customers.where((c) => jobs.any((j) => j.customerId == c.id)).toList();
      if (_customerId == null && withJobs.isNotEmpty) _customerId = withJobs.first.id;
    });
  }

  String _personName(String id) => _people.where((p) => p.id == id).map((p) => p.name).firstOrNull ?? tr('farm_unknown_person');

  String _fieldName(String id) => _fields.where((f) => f.id == id).map((f) => f.name).firstOrNull ?? '-';

  /// Everyone with a stake in this bill: the team, anyone with a recorded day, and the leader.
  List<String> _peopleOn(Job job) {
    final ids = {...job.workerIds, for (final day in job.days.values) ...day.keys, if (job.leaderId != null && job.leaderId!.isNotEmpty) job.leaderId!};
    return ids.toList()..sort((a, b) => _personName(a).toLowerCase().compareTo(_personName(b).toLowerCase()));
  }

  int _pendingFor(Job job, String id) => job.days.values.where((d) => d[id]?.wagePending == true).length;

  Future<void> _saveJob(LabourJob updated) async {
    final all = await _store.labourJobs();
    await _store.saveLabourJobs([for (final j in all) j.id == updated.id ? updated : j]);
    await _load();
  }

  Future<void> _pay(LabourJob lj, String workerId) async {
    final owed = balanceForWorker(lj.job, workerId);
    final amount = TextEditingController(text: (owed / 100).toStringAsFixed(owed % 100 == 0 ? 0 : 2));
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trf('farm_pay_title', {'name': _personName(workerId)})),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(trf('farm_still_owed', {'amt': _rs(owed)})),
            const SizedBox(height: 12),
            TextField(
              controller: amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
              decoration: InputDecoration(prefixText: '₹ ', labelText: tr('farm_paid_now')),
            ),
            const SizedBox(height: 8),
            TextField(controller: note, decoration: InputDecoration(labelText: tr('farm_note_opt'), hintText: tr('farm_note_cash_hint'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('farm_save_payment'))),
        ],
      ),
    );
    final value = double.tryParse(amount.text.trim());
    final noteText = note.text;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      amount.dispose();
      note.dispose();
    });
    if (ok != true) return;
    if (value == null) {
      setState(() => _error = tr('farm_type_amount_paid'));
      return;
    }
    try {
      final job = addPayout(lj.job, workerId: workerId, paise: (value * 100).round(), date: DateTime.now(), today: DateTime.now(), note: noteText);
      setState(() => _error = null);
      await _saveJob(lj.withJob(job));
    } on ArgumentError catch (e) {
      setState(() => _error = '${e.message}');
    } on StateError catch (e) {
      setState(() => _error = '${e.message}');
    }
  }

  Future<void> _close(LabourJob lj) async {
    try {
      final job = closeJob(lj.job, endDate: DateTime.now(), today: DateTime.now());
      setState(() => _error = null);
      await _saveJob(lj.withJob(job));
    } on ArgumentError catch (e) {
      setState(() => _error = '${e.message}');
    } on StateError catch (e) {
      setState(() => _error = '${e.message}');
    }
  }

  Future<void> _reopen(LabourJob lj) async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('farm_reopen_title')),
        content: TextField(controller: reason, autofocus: true, decoration: InputDecoration(labelText: tr('farm_why_8'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('farm_reopen'))),
        ],
      ),
    );
    final why = reason.text;
    WidgetsBinding.instance.addPostFrameCallback((_) => reason.dispose());
    if (ok != true) return;
    try {
      final job = reopenJob(lj.job, reason: why, at: DateTime.now());
      setState(() => _error = null);
      await _saveJob(lj.withJob(job));
    } on ArgumentError catch (e) {
      setState(() => _error = '${e.message}');
    } on StateError catch (e) {
      setState(() => _error = '${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final withJobs = _customers.where((cu) => _jobs.any((j) => j.customerId == cu.id)).toList();
    final mine = _jobs.where((j) => j.customerId == _customerId).toList()..sort((a, b) => (a.job.closed ? 1 : 0).compareTo(b.job.closed ? 1 : 0));
    var earned = 0, paid = 0, owed = 0;
    for (final lj in mine) {
      for (final id in _peopleOn(lj.job)) {
        earned += earnedByWorker(lj.job, id);
        paid += paidToWorker(lj.job, id);
      }
      owed += amountStillOwed(lj.job);
    }

    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('farm_settle_title'))),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : withJobs.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(tr('farm_settle_empty'), style: TextStyle(color: c.muted), textAlign: TextAlign.center)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final cu in withJobs)
                          ChoiceChip(label: Text(cu.name), selected: _customerId == cu.id, onSelected: (_) => setState(() => _customerId = cu.id)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(_error!, style: TextStyle(color: c.expense, fontWeight: FontWeight.w700)),
                      ),
                    Card(
                      elevation: 0,
                      color: c.raised,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: c.border)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(tr('farm_total_customer'), style: TextStyle(color: c.muted)),
                            const SizedBox(height: 8),
                            _line(c, tr('farm_earned_label'), _rs(earned)),
                            _line(c, tr('farm_paid_so_far'), _rs(paid)),
                            const Divider(),
                            _line(c, tr('farm_still_to_pay'), _rs(owed), strong: true),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final lj in mine) _billCard(c, lj),
                  ],
                ),
    );
  }

  Widget _billCard(MonovaColors c, LabourJob lj) {
    final job = lj.job;
    final pendingTotal = job.pendingWageCount;
    final owed = amountStillOwed(job);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 0,
      color: c.raised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: c.border)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(_fieldName(lj.fieldId), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.ink))),
                Chip(label: Text(job.closed ? tr('farm_closed') : tr('farm_open')), backgroundColor: job.closed ? c.border : c.accentStart.withValues(alpha: 0.18)),
              ],
            ),
            Text(trf('farm_work_days', {'n': job.actualDays}), style: TextStyle(color: c.muted)),
            const SizedBox(height: 8),
            for (final id in _peopleOn(job)) _personRow(c, lj, id),
            const Divider(height: 22),
            if (job.closed)
              Row(
                children: [
                  Expanded(child: Text(job.actualEnd == null ? tr('farm_bill_closed') : trf('farm_closed_on', {'date': _dayText(job.actualEnd!)}), style: TextStyle(color: c.muted))),
                  TextButton(onPressed: () => _reopen(lj), child: Text(tr('farm_reopen'))),
                ],
              )
            else ...[
              if (pendingTotal > 0)
                Text(trf(pendingTotal == 1 ? 'farm_wages_to_enter_one' : 'farm_wages_to_enter_many', {'n': pendingTotal}), style: TextStyle(color: c.expense)),
              if (owed > 0) Text(trf('farm_owed_pay_first', {'amt': _rs(owed)}), style: TextStyle(color: c.expense)),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: pendingTotal == 0 && owed == 0 ? () => _close(lj) : null,
                  child: Text(tr('farm_close_bill'), style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _personRow(MonovaColors c, LabourJob lj, String id) {
    final job = lj.job;
    final owed = balanceForWorker(job, id);
    final pending = _pendingFor(job, id);
    final isLeader = id == job.leaderId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${_personName(id)}${isLeader ? '  ${tr('farm_mestri_tag')}' : ''}', style: TextStyle(fontWeight: FontWeight.w800, color: c.ink)),
                Text(
                  '${trf('farm_person_summary', {'days': job.daysFor(id), 'earned': _rs(earnedByWorker(job, id)), 'paid': _rs(paidToWorker(job, id))})}${pending > 0 ? ' · ${trf('farm_person_pending', {'n': pending})}' : ''}'
                  '${isLeader && job.leaderCommissionTotal > 0 ? '\n${trf('farm_leader_breakdown', {'wages': _rs(job.confirmedFor(id)), 'commission': _rs(job.leaderCommissionTotal)})}' : ''}',
                  style: TextStyle(color: c.muted, fontSize: 13),
                ),
              ],
            ),
          ),
          Text(_rs(owed < 0 ? 0 : owed), style: TextStyle(fontWeight: FontWeight.w800, color: owed > 0 ? c.expense : c.ink)),
          if (!job.closed && owed > 0)
            TextButton(onPressed: () => _pay(lj, id), child: Text(tr('farm_pay'))),
        ],
      ),
    );
  }

  Widget _line(MonovaColors c, String label, String value, {bool strong = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(color: c.muted)),
            Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: strong ? 20 : 16, color: strong ? c.accentStart : c.ink)),
          ],
        ),
      );
}
