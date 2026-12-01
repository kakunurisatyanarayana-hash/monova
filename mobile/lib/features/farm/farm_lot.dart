import 'package:flutter/material.dart';

import '../../core/agri/agri_model.dart';
import '../../core/agri/farm_hierarchy.dart';
import '../../core/agri/farm_store_json.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

String _day(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
String _rs(int paise) => '₹ ${(paise / 100).toStringAsFixed(2)}';
String _id() => DateTime.now().microsecondsSinceEpoch.toString();

/// Replaces one lot inside its crop period and saves the whole hierarchy.
Future<void> _saveLot(FarmStore store, String periodId, Lot lot) async {
  final periods = await store.periods();
  await store.savePeriods([
    for (final p in periods)
      if (p.id == periodId)
        CropPeriod(
          id: p.id,
          customerId: p.customerId,
          fieldId: p.fieldId,
          crop: p.crop,
          variety: p.variety,
          startDate: p.startDate,
          endDate: p.endDate,
          harvestDate: p.harvestDate,
          notes: p.notes,
          lots: [for (final l in p.lots) l.id == lot.id ? lot : l],
        )
      else
        p,
  ]);
}

/// One crop period: its dates (editable) and its lots. Tap a lot to open its bag register.
class PeriodScreen extends StatefulWidget {
  const PeriodScreen({super.key, required this.periodId});

  final String periodId;

  @override
  State<PeriodScreen> createState() => _PeriodScreenState();
}

class _PeriodScreenState extends State<PeriodScreen> {
  final _store = FarmStore();
  CropPeriod? _period;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = (await _store.periods()).where((x) => x.id == widget.periodId).firstOrNull;
    if (mounted) setState(() => _period = p);
  }

  Future<void> _editDates() async {
    final p = _period;
    if (p == null) return;
    DateTime start = p.startDate;
    DateTime? end = p.endDate;
    DateTime? harvest = p.harvestDate;
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Edit dates'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _DateRow(label: 'Start', value: start, onPick: (d) => setD(() => start = d)),
              _DateRow(label: 'Harvest', value: harvest, onPick: (d) => setD(() => harvest = d)),
              _DateRow(label: 'End', value: end, onPick: (d) => setD(() => end = d)),
              if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final problem = checkPeriodDates(start: start, end: end, harvest: harvest);
                if (problem != null) {
                  setD(() => error = problem);
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Save dates'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final periods = await _store.periods();
    await _store.savePeriods([
      for (final x in periods)
        if (x.id == p.id)
          CropPeriod(id: x.id, customerId: x.customerId, fieldId: x.fieldId, crop: x.crop, variety: x.variety, startDate: start, endDate: end, harvestDate: harvest, notes: x.notes, lots: x.lots)
        else
          x,
    ]);
    await _load();
  }

  Future<void> _newLot() async {
    final p = _period;
    if (p == null) return;
    final number = TextEditingController(text: '${p.lots.length + 1}');
    final bags = TextEditingController(text: '100');
    DateTime date = DateTime.now();
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('New lot'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: number, decoration: const InputDecoration(labelText: 'Lot number')),
              const SizedBox(height: 8),
              TextField(controller: bags, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Number of bags')),
              const SizedBox(height: 8),
              _DateRow(label: 'Lot date', value: date, onPick: (d) => setD(() => date = d)),
              if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final problem = checkLotNumber(p, number.text);
                if (problem != null) return setD(() => error = problem);
                final n = int.tryParse(bags.text.trim());
                if (n == null || n <= 0) return setD(() => error = 'Enter the number of bags (1 or more).');
                Navigator.pop(ctx, true);
              },
              child: const Text('Create lot'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final lot = newLot(id: _id(), lotNumber: number.text, lotDate: date, bagCount: int.parse(bags.text.trim()));
    final periods = await _store.periods();
    await _store.savePeriods([
      for (final x in periods)
        if (x.id == p.id)
          CropPeriod(id: x.id, customerId: x.customerId, fieldId: x.fieldId, crop: x.crop, variety: x.variety, startDate: x.startDate, endDate: x.endDate, harvestDate: x.harvestDate, notes: x.notes, lots: [...x.lots, lot])
        else
          x,
    ]);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final p = _period;
    if (p == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final totals = customerTotals([p]);
    return Scaffold(
      appBar: AppBar(
        title: Text('${p.crop}${p.variety.isEmpty ? '' : ' (${p.variety})'}'),
        actions: [IconButton(tooltip: 'Edit dates', onPressed: _editDates, icon: const Icon(Icons.edit_calendar_rounded))],
      ),
      floatingActionButton: FloatingActionButton.extended(onPressed: _newLot, icon: const Icon(Icons.add), label: const Text('New lot')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          MonovaCard(
            gradient: c.hero,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${_day(p.startDate)}  to  ${p.endDate == null ? 'open' : _day(p.endDate!)}', style: TextStyle(color: c.onAccent)),
                if (p.harvestDate != null) Text('Harvest ${_day(p.harvestDate!)}', style: TextStyle(color: c.onAccent.withValues(alpha: 0.85))),
                const SizedBox(height: 10),
                Text('${p.lots.length} lot(s)  ·  value ${_rs(totals.valuePaise)}  ·  due ${_rs(totals.duePaise)}', style: TextStyle(color: c.onAccent, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (p.lots.isEmpty) Text('No lots yet. Create the first lot for this harvest.', style: TextStyle(color: c.muted)),
          for (final l in p.lots)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: MonovaCard(
                padding: const EdgeInsets.all(14),
                onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LotScreen(periodId: p.id, lotId: l.id)));
                  await _load();
                },
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: c.accentStart.withValues(alpha: 0.15),
                      child: Text(l.lotNumber, style: TextStyle(color: c.accentStart, fontWeight: FontWeight.w800, fontSize: 12)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Lot ${l.lotNumber}  ·  ${l.bagCount} bags  ·  ${_day(l.lotDate)}', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
                          Text(
                            '${l.bagWeights.where((w) => w != null).length}/${l.bagCount} weighed'
                            '${l.netKg == null ? '' : '  ·  net ${l.netKg!.toStringAsFixed(1)} kg'}  ·  ${lotStatusLabel(l.status)}',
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
}

class _DateRow extends StatelessWidget {
  const _DateRow({required this.label, required this.value, required this.onPick});

  final String label;
  final DateTime? value;
  final void Function(DateTime) onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final d = await showDatePicker(context: context, initialDate: value ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2035));
        if (d != null) onPick(d);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(child: Text(label, style: TextStyle(color: c.muted))),
            Text(value == null ? 'Not set' : _day(value!), style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
            const SizedBox(width: 6),
            Icon(Icons.edit_calendar_outlined, size: 18, color: c.accentStart),
          ],
        ),
      ),
    );
  }
}

/// One lot: the bag register (tap a bag to weigh it), the deduction, the rate, expenses and payments.
class LotScreen extends StatefulWidget {
  const LotScreen({super.key, required this.periodId, required this.lotId});

  final String periodId;
  final String lotId;

  @override
  State<LotScreen> createState() => _LotScreenState();
}

class _LotScreenState extends State<LotScreen> {
  final _store = FarmStore();
  Lot? _lot;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final periods = await _store.periods();
    final p = periods.where((x) => x.id == widget.periodId).firstOrNull;
    final l = p?.lots.where((x) => x.id == widget.lotId).firstOrNull;
    if (mounted) setState(() => _lot = l);
  }

  Future<void> _apply(Lot next) async {
    await _saveLot(_store, widget.periodId, next);
    setState(() {
      _lot = next;
      _error = null;
    });
  }

  /// Runs a change and shows its refusal (for example a payment that is too large) instead of crashing.
  Future<void> _try(Lot Function(Lot) change) async {
    final lot = _lot;
    if (lot == null) return;
    try {
      await _apply(change(lot));
    } on ArgumentError catch (e) {
      setState(() => _error = e.message.toString());
    } on StateError catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _weighBag(int bagNumber) async {
    final lot = _lot;
    if (lot == null) return;
    final current = lot.bagWeights.length >= bagNumber ? lot.bagWeights[bagNumber - 1] : null;
    final ctrl = TextEditingController(text: current == null ? '' : '$current');
    final result = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Bag $bagNumber weight'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
              decoration: const InputDecoration(suffixText: 'kg'),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final step in [-1.0, -0.5, 0.5, 1.0])
                  ActionChip(
                    label: Text('${step > 0 ? '+' : ''}$step'),
                    onPressed: () {
                      final v = (double.tryParse(ctrl.text.trim()) ?? 0) + step;
                      ctrl.text = v.toStringAsFixed(1);
                    },
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(ctrl.text.trim());
              if (v == null || v <= 0) return;
              Navigator.pop(ctx, v);
            },
            child: const Text('Save bag'),
          ),
        ],
      ),
    );
    _disposeLater(ctrl);
    if (result == null) return;
    await _try((l) => setBagWeight(l, bagNumber, result));
  }

  Future<void> _pasteWeights() async {
    final ctrl = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Paste the bag weights'),
        content: TextField(
          controller: ctrl,
          maxLines: 6,
          decoration: const InputDecoration(hintText: '52.5, 51, 49.8 ... one weight per bag, in order'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Use these weights')),
        ],
      ),
    );
    _disposeLater(ctrl);
    final lot = _lot;
    if (text == null || lot == null) return;
    final r = pasteBagWeights(lot, text);
    await _apply(r.lot);
    if (r.problems.isNotEmpty && mounted) {
      setState(() => _error = r.problems.join('\n'));
    }
  }

  Future<void> _pickDeduction() async {
    final lot = _lot;
    if (lot == null) return;
    var method = lot.deduction.method;
    final bags = TextEditingController(text: lot.deduction.bags == 0 ? '${lot.bagCount}' : '${lot.deduction.bags}');
    final bagKg = TextEditingController(text: lot.deduction.bagWeightKg == 0 ? '' : '${lot.deduction.bagWeightKg}');
    final per100 = TextEditingController(text: lot.deduction.kgPer100 == 0 ? '' : '${lot.deduction.kgPer100}');
    final manual = TextEditingController(text: lot.deduction.manualKg == 0 ? '' : '${lot.deduction.manualKg}');
    final reason = TextEditingController();
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Weight deduction (tharam)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in DeductionMethod.values)
                      ChoiceChip(label: Text(deductionLabel(m)), selected: method == m, onSelected: (_) => setD(() => method = m)),
                  ],
                ),
                const SizedBox(height: 12),
                if (method == DeductionMethod.perBag) ...[
                  TextField(controller: bags, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Number of bags')),
                  TextField(controller: bagKg, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Empty bag weight', suffixText: 'kg')),
                ],
                if (method == DeductionMethod.per100Kg)
                  TextField(controller: per100, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Deduction for every 100 kg', suffixText: 'kg')),
                if (method == DeductionMethod.manual)
                  TextField(controller: manual, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Total deduction', suffixText: 'kg')),
                const SizedBox(height: 8),
                TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason for this setting (required)')),
                if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final setting = DeductionSetting(
      method: method,
      bags: int.tryParse(bags.text.trim()) ?? 0,
      bagWeightKg: double.tryParse(bagKg.text.trim()) ?? 0,
      kgPer100: double.tryParse(per100.text.trim()) ?? 0,
      manualKg: double.tryParse(manual.text.trim()) ?? 0,
    );
    await _try((l) => setLotDeduction(l, setting, reason: reason.text, at: DateTime.now()));
  }

  Future<void> _askRate() async {
    final lot = _lot;
    if (lot == null) return;
    final ctrl = TextEditingController(text: lot.ratePerKgPaise == null ? '' : '${lot.ratePerKgPaise! / 100}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rate per kg of net weight'),
        content: TextField(controller: ctrl, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(prefixText: '₹ ', suffixText: 'per kg')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save rate')),
        ],
      ),
    );
    final rupees = double.tryParse(ctrl.text.trim());
    _disposeLater(ctrl);
    if (ok != true || rupees == null) return;
    await _try((l) => setLotRate(l, (rupees * 100).round()));
  }

  Future<void> _addAmount({required bool isPayment}) async {
    final amount = TextEditingController();
    final label = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isPayment ? 'Add a payment' : 'Add an expense'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: amount, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(prefixText: '₹ ', labelText: 'Amount')),
            const SizedBox(height: 8),
            TextField(controller: label, decoration: InputDecoration(labelText: isPayment ? 'Note (for example, advance)' : 'What was it for? (for example, transport)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );
    final rupees = double.tryParse(amount.text.trim());
    final text = label.text.trim();
    _disposeLater(amount);
    _disposeLater(label);
    if (ok != true || rupees == null) return;
    final item = LotAmount(paise: (rupees * 100).round(), date: DateTime.now(), label: text);
    await _try((l) => isPayment ? addLotPayment(l, item) : addLotExpense(l, item));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final lot = _lot;
    if (lot == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final weighed = lot.bagWeights.where((w) => w != null).length;
    return Scaffold(
      appBar: AppBar(title: Text('Lot ${lot.lotNumber}  ·  ${_day(lot.lotDate)}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          MonovaCard(
            gradient: c.hero,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(lotStatusLabel(lot.status), style: TextStyle(color: c.onAccent, fontWeight: FontWeight.w800, fontSize: 18))),
                    Text('$weighed/${lot.bagCount} bags', style: TextStyle(color: c.onAccent, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    _kv(c, 'Gross', lot.grossKg == null ? 'pending' : '${lot.grossKg!.toStringAsFixed(1)} kg'),
                    _kv(c, 'Deduction', lot.deductionTotalKg == null ? 'pending' : '${lot.deductionTotalKg!.toStringAsFixed(1)} kg'),
                    _kv(c, 'Net', lot.netKg == null ? 'pending' : '${lot.netKg!.toStringAsFixed(1)} kg'),
                    _kv(c, 'Rate', lot.ratePerKgPaise == null ? 'pending' : '${_rs(lot.ratePerKgPaise!)}/kg'),
                    _kv(c, 'Value', lot.valuePaise == null ? 'pending' : _rs(lot.valuePaise!)),
                    _kv(c, 'Balance', lot.balancePaise == null ? 'pending' : _rs(lot.balancePaise!)),
                  ],
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            MonovaCard(padding: const EdgeInsets.all(12), child: Text(_error!, style: TextStyle(color: c.expense, height: 1.4))),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Text('Bag register', style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 16))),
              OutlinedButton.icon(onPressed: _pasteWeights, icon: const Icon(Icons.content_paste_rounded, size: 18), label: const Text('Paste all')),
            ],
          ),
          const SizedBox(height: 4),
          Text('Tap a bag to enter its weight. Green means weighed; grey is still to weigh.', style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < lot.bagCount; i++) _bagTile(c, lot, i),
            ],
          ),
          const SizedBox(height: 18),
          Text('Deduction (tharam)', style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 6),
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(child: Text(deductionLabel(lot.deduction.method), style: TextStyle(color: c.ink, fontWeight: FontWeight.w700))),
                FilledButton.tonal(onPressed: _pickDeduction, child: const Text('Change')),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Rate and money', style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 6),
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Rate per kg', style: TextStyle(color: c.muted))),
                    FilledButton.tonal(onPressed: _askRate, child: Text(lot.ratePerKgPaise == null ? 'Enter rate' : 'Change rate')),
                  ],
                ),
                const Divider(),
                Row(
                  children: [
                    Expanded(child: Text('Expenses: ${_rs(lot.expensesPaise)}', style: TextStyle(color: c.muted))),
                    OutlinedButton.icon(onPressed: () => _addAmount(isPayment: false), icon: const Icon(Icons.remove_circle_outline, size: 18), label: const Text('Expense')),
                  ],
                ),
                Row(
                  children: [
                    Expanded(child: Text('Paid: ${_rs(lot.paidPaise)}', style: TextStyle(color: c.muted))),
                    FilledButton.icon(onPressed: () => _addAmount(isPayment: true), icon: const Icon(Icons.add_card_rounded, size: 18), label: const Text('Payment')),
                  ],
                ),
              ],
            ),
          ),
          if (lot.edits.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Changes recorded', style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
            for (final e in lot.edits) Text('${_day(e.at)}: ${e.reason}', style: TextStyle(color: c.muted, fontSize: 12)),
          ],
        ],
      ),
    );
  }

  Widget _bagTile(MonovaColors c, Lot lot, int i) {
    final w = i < lot.bagWeights.length ? lot.bagWeights[i] : null;
    final done = w != null;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _weighBag(i + 1),
      child: Container(
        width: 64,
        height: 64,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: done ? c.income.withValues(alpha: 0.18) : c.glassFill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: done ? c.income : c.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${i + 1}', style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
            Text(done ? w.toStringAsFixed(1) : '-', style: TextStyle(color: done ? c.income : c.muted, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget _kv(MonovaColors c, String k, String v) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: TextStyle(color: c.onAccent.withValues(alpha: 0.8), fontSize: 11)),
          Text(v, style: TextStyle(color: c.onAccent, fontWeight: FontWeight.w800)),
        ],
      );
}

/// A dialog's text field may still be on screen while it closes, so its controller is released after the frame.
void _disposeLater(TextEditingController c) => WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
