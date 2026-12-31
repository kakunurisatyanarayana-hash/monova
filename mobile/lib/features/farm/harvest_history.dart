import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';

import '../../core/agri/agri_model.dart';
import '../../core/agri/farm_hierarchy.dart';
import '../../core/agri/farm_manage.dart';
import '../../core/agri/farm_store_json.dart';
import '../../core/theme.dart';
import 'farm_lot.dart';

class _LotRow {
  const _LotRow({required this.period, required this.lot, required this.customer, required this.field});
  final CropPeriod period;
  final Lot lot;
  final String customer;
  final String field;
}

/// Every saved lot, newest first. Each one can be opened to edit, or deleted with a reason.
class HarvestHistoryView extends StatefulWidget {
  const HarvestHistoryView({super.key});

  @override
  State<HarvestHistoryView> createState() => _HarvestHistoryViewState();
}

class _HarvestHistoryViewState extends State<HarvestHistoryView> {
  final _store = FarmStore();
  List<_LotRow> _rows = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final customers = await _store.customers();
    final fields = await _store.fields();
    final periods = await _store.periods();
    final rows = <_LotRow>[];
    for (final p in periods) {
      final customer = customers.where((c) => c.id == p.customerId).map((c) => c.name).firstOrNull ?? '-';
      final field = fields.where((f) => f.id == p.fieldId).map((f) => f.name).firstOrNull ?? '-';
      for (final l in p.lots) {
        rows.add(_LotRow(period: p, lot: l, customer: customer, field: field));
      }
    }
    rows.sort((a, b) => b.lot.lotDate.compareTo(a.lot.lotDate));
    if (mounted) {
      setState(() {
        _rows = rows;
        _loaded = true;
      });
    }
  }

  Future<void> _edit(_LotRow r) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LotScreen(periodId: r.period.id, lotId: r.lot.id)));
    await _reload();
  }

  Future<void> _delete(_LotRow r) async {
    final reason = TextEditingController();
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(trf('farm_hh_delete_title', {'n': r.lot.lotNumber})),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(trf('farm_hh_delete_body', {'customer': r.customer, 'field': r.field})),
              const SizedBox(height: 12),
              TextField(
                controller: reason,
                autofocus: true,
                decoration: InputDecoration(labelText: tr('farm_why_deleted'), errorText: error),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('farm_keep_it'))),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
              onPressed: () {
                if (checkEditReason(reason.text) != null) {
                  setD(() => error = checkEditReason(reason.text));
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: Text(tr('common_delete')),
            ),
          ],
        ),
      ),
    );
    final why = reason.text;
    WidgetsBinding.instance.addPostFrameCallback((_) => reason.dispose());
    if (ok != true) return;
    final problem = await deleteLot(_store, periodId: r.period.id, lotId: r.lot.id, reason: why, at: DateTime.now());
    if (problem != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem)));
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    if (_rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(tr('farm_hh_empty'), style: TextStyle(color: c.muted, fontSize: 16), textAlign: TextAlign.center),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: _rows.length,
      itemBuilder: (_, i) {
        final r = _rows[i];
        final l = r.lot;
        final due = l.balancePaise;
        final status = due == null
            ? (l.weightsComplete ? tr('farm_status_rate_pending') : trf('farm_status_bags_weighed', {'done': l.bagWeights.where((w) => w != null).length, 'total': l.bagCount}))
            : due <= 0
                ? tr('farm_status_settled')
                : trf('farm_status_still_due', {'amt': (due / 100).toStringAsFixed(2)});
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
                    onTap: () => _edit(r),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(trf('farm_lot_title', {'n': l.lotNumber, 'crop': r.period.crop}), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.ink)),
                        Text('${r.customer} · ${r.field}', style: TextStyle(color: c.muted)),
                        Text('${_dayText(l.lotDate)}  ·  ${l.netKg == null ? tr('farm_weights_incomplete') : trf('farm_kg_net', {'kg': l.netKg!.toStringAsFixed(1)})}', style: TextStyle(color: c.muted)),
                        const SizedBox(height: 4),
                        Text(status, style: TextStyle(fontWeight: FontWeight.w700, color: due != null && due > 0 ? c.expense : c.ink)),
                      ],
                    ),
                  ),
                ),
                IconButton(tooltip: tr('farm_edit'), onPressed: () => _edit(r), icon: const Icon(Icons.edit_outlined)),
                IconButton(tooltip: tr('common_delete'), onPressed: () => _delete(r), icon: Icon(Icons.delete_outline, color: c.expense)),
              ],
            ),
          ),
        );
      },
    );
  }

  String _dayText(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}
