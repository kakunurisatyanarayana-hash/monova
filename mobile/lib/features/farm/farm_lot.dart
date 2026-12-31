import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';

import '../../core/agri/agri_model.dart';
import '../../core/agri/farm_hierarchy.dart';
import '../../core/agri/farm_store_json.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

String _day(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
String _rs(int paise) => '₹ ${(paise / 100).toStringAsFixed(2)}';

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
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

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
        title: Text(trf('farm_bag_weight_title', {'n': bagNumber})),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(onChanged: (_) => _clearError(), 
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
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('common_cancel'))),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(ctrl.text.trim());
              if (v == null || v <= 0) return;
              Navigator.pop(ctx, v);
            },
            child: Text(tr('farm_save_bag')),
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
        title: Text(tr('farm_paste_title')),
        content: TextField(onChanged: (_) => _clearError(), 
          controller: ctrl,
          maxLines: 6,
          decoration: InputDecoration(hintText: tr('farm_paste_hint2')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('common_cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: Text(tr('farm_use_weights'))),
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
    final limitKg = TextEditingController(text: lot.deduction.limitKg == 0 ? '' : '${lot.deduction.limitKg}');
    final cutKg = TextEditingController(text: lot.deduction.cutKg == 0 ? '' : '${lot.deduction.cutKg}');
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(tr('farm_ded_dialog_title')),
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
                  TextField(onChanged: (_) => _clearError(), controller: bags, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('farm_num_bags'))),
                  TextField(onChanged: (_) => _clearError(), controller: bagKg, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: tr('farm_empty_bag_weight'), suffixText: 'kg')),
                ],
                if (method == DeductionMethod.per100Kg)
                  TextField(onChanged: (_) => _clearError(), controller: per100, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: tr('farm_ded_every100'), suffixText: 'kg')),
                if (method == DeductionMethod.manual)
                  TextField(onChanged: (_) => _clearError(), controller: manual, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: tr('farm_total_ded'), suffixText: 'kg')),
                if (method == DeductionMethod.overLimit) ...[
                  TextField(onChanged: (_) => _clearError(), controller: limitKg, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: tr('farm_ded_heavier'), suffixText: 'kg')),
                  TextField(onChanged: (_) => _clearError(), controller: cutKg, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: tr('farm_cut_from_bag'), suffixText: 'kg')),
                ],
                const SizedBox(height: 8),
                TextField(onChanged: (_) => _clearError(), controller: reason, decoration: InputDecoration(labelText: tr('farm_ded_reason'))),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('farm_apply')),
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
      limitKg: double.tryParse(limitKg.text.trim()) ?? 0,
      cutKg: double.tryParse(cutKg.text.trim()) ?? 0,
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
        title: Text(tr('farm_rate_dialog_title')),
        content: TextField(onChanged: (_) => _clearError(), controller: ctrl, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(prefixText: '₹ ', suffixText: tr('farm_per_kg_suffix'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('farm_save_rate'))),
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
        title: Text(isPayment ? tr('farm_add_payment') : tr('farm_add_expense')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(onChanged: (_) => _clearError(), controller: amount, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(prefixText: '₹ ', labelText: tr('farm_amount'))),
            const SizedBox(height: 8),
            TextField(onChanged: (_) => _clearError(), controller: label, decoration: InputDecoration(labelText: isPayment ? tr('farm_note_advance') : tr('farm_expense_for'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('farm_add'))),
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
      appBar: AppBar(title: MonovaPageTitle(trf('farm_lot_bar', {'n': lot.lotNumber, 'date': _day(lot.lotDate)}))),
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
                    Text(trf('farm_bags_count', {'done': weighed, 'total': lot.bagCount}), style: TextStyle(color: c.onAccent, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    _kv(c, tr('farm_gross'), lot.grossKg == null ? tr('farm_pending') : '${lot.grossKg!.toStringAsFixed(1)} kg'),
                    _kv(c, tr('farm_sec_deduction'), lot.deductionTotalKg == null ? tr('farm_pending') : '${lot.deductionTotalKg!.toStringAsFixed(1)} kg'),
                    _kv(c, tr('farm_net'), lot.netKg == null ? tr('farm_pending') : '${lot.netKg!.toStringAsFixed(1)} kg'),
                    _kv(c, tr('farm_rate'), lot.ratePerKgPaise == null ? tr('farm_pending') : '${_rs(lot.ratePerKgPaise!)}/kg'),
                    _kv(c, tr('farm_value'), lot.valuePaise == null ? tr('farm_pending') : _rs(lot.valuePaise!)),
                    _kv(c, tr('farm_balance'), lot.balancePaise == null ? tr('farm_pending') : _rs(lot.balancePaise!)),
                  ],
                ),
              ],
            ),
          ),
          FormErrorLine(_error),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Text(tr('farm_bag_register'), style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 16))),
              OutlinedButton.icon(onPressed: _pasteWeights, icon: const Icon(Icons.content_paste_rounded, size: 18), label: Text(tr('farm_paste_all'))),
            ],
          ),
          const SizedBox(height: 4),
          Text(tr('farm_tap_bag_hint2'), style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < lot.bagCount; i++) _bagTile(c, lot, i),
            ],
          ),
          const SizedBox(height: 18),
          Text(tr('farm_ded_tharam'), style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 6),
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(child: Text(deductionLabel(lot.deduction.method), style: TextStyle(color: c.ink, fontWeight: FontWeight.w700))),
                FilledButton.tonal(onPressed: _pickDeduction, child: Text(tr('farm_change'))),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(tr('farm_rate_money'), style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 6),
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: Text(tr('farm_rate_per_kg'), style: TextStyle(color: c.muted))),
                    FilledButton.tonal(onPressed: _askRate, child: Text(lot.ratePerKgPaise == null ? tr('farm_enter_rate') : tr('farm_change_rate'))),
                  ],
                ),
                const Divider(),
                Row(
                  children: [
                    Expanded(child: Text(trf('farm_expenses_amt', {'amt': _rs(lot.expensesPaise)}), style: TextStyle(color: c.muted))),
                    OutlinedButton.icon(onPressed: () => _addAmount(isPayment: false), icon: const Icon(Icons.remove_circle_outline, size: 18), label: Text(tr('farm_expense'))),
                  ],
                ),
                Row(
                  children: [
                    Expanded(child: Text(trf('farm_paid_amt', {'amt': _rs(lot.paidPaise)}), style: TextStyle(color: c.muted))),
                    FilledButton.icon(onPressed: () => _addAmount(isPayment: true), icon: const Icon(Icons.add_card_rounded, size: 18), label: Text(tr('farm_payment'))),
                  ],
                ),
              ],
            ),
          ),
          if (lot.edits.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(tr('farm_changes_recorded'), style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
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
