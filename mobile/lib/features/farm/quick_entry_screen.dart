import 'package:flutter/material.dart';

import '../../core/i18n.dart';

import '../../shared/calendar_nav.dart';

import '../../core/agri/agri_model.dart';
import '../../core/agri/bag_text.dart';
import '../../core/agri/farm_hierarchy.dart';
import '../../core/agri/farm_store_json.dart';
import '../../core/agri/quick_entry.dart';
import '../../core/bill_scanner.dart';
import '../../core/data_revision.dart';
import '../../core/theme.dart';
import 'farm_picker.dart';
import 'harvest_history.dart';

const _crops = ['Paddy', 'Cotton', 'Maize', 'Groundnut', 'Chilli', 'Sugarcane', 'Other'];

/// One page for a harvest: who, where, what, the bags, the deduction, the price and what has been paid.
/// Everything is on this page, so nothing needs a second screen to finish a lot.
class QuickEntryScreen extends StatefulWidget {
  const QuickEntryScreen({super.key});

  @override
  State<QuickEntryScreen> createState() => _QuickEntryScreenState();
}

class _QuickEntryScreenState extends State<QuickEntryScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this)..addListener(() => setState(() {}));

  final _store = FarmStore();
  final _customer = TextEditingController();
  final _mobile = TextEditingController();
  final _field = TextEditingController();
  final _variety = TextEditingController();
  final _otherCrop = TextEditingController();
  final _lotNo = TextEditingController(text: '1');
  final _bags = TextEditingController(text: '100');
  final _rate = TextEditingController();
  final _paid = TextEditingController();
  final _paste = TextEditingController();
  final _dedBagKg = TextEditingController();
  final _dedPer100 = TextEditingController();
  final _dedLimit = TextEditingController();
  final _dedCut = TextEditingController();

  String _crop = 'Paddy';
  DateTime _date = _today();
  List<double?> _weights = List<double?>.filled(100, null);
  DeductionMethod _dedMethod = DeductionMethod.none;
  bool _perQuintal = false;
  bool _pasteOpen = false;
  String? _note;
  List<Customer> _customers = const [];
  List<Field> _fields = const [];
  String? _error;
  bool _saving = false;
  int _idCounter = 0;
  List<String> _savedCrops = const [];

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    _loadKnown();
  }

  @override
  void dispose() {
    _tabs.dispose();
    for (final c in [_customer, _mobile, _field, _variety, _otherCrop, _lotNo, _bags, _rate, _paid, _paste, _dedBagKg, _dedPer100, _dedLimit, _dedCut]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadKnown() async {
    final c = await _store.customers();
    final f = await _store.fields();
    final sc = await savedCrops();
    if (mounted) {
      setState(() {
        _customers = c;
        _fields = f;
        _savedCrops = sc;
      });
    }
  }

  // ------------------------------------------------------------ derived values

  /// The usual crops, then any crop used before, then "Other".
  List<String> get _cropChoices => [..._crops.where((c) => c != 'Other'), ..._savedCrops.where((c) => !_crops.contains(c)), 'Other'];

  String get _cropName => _crop == 'Other' ? _otherCrop.text.trim() : _crop;
  int get _bagCount => int.tryParse(_bags.text.trim()) ?? 0;
  int get _weighed => _weights.where((w) => w != null).length;
  double get _totalKg => _weights.fold<double>(0, (a, w) => a + (w ?? 0));
  bool get _allWeighed => _bagCount > 0 && _weighed == _bagCount;
  double _num(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  DeductionSetting get _deduction => DeductionSetting(
        method: _dedMethod,
        bags: _bagCount,
        bagWeightKg: _num(_dedBagKg),
        kgPer100: _num(_dedPer100),
        limitKg: _num(_dedLimit),
        cutKg: _num(_dedCut),
      );

  double get _deductionKg => _weighed == 0 ? 0 : deductionKg(_deduction, _totalKg, bagWeights: _weights);
  double get _netKg => _totalKg - _deductionKg;
  String? get _deductionProblem => _weighed == 0 ? null : checkDeduction(_deduction, _totalKg, bagWeights: _weights);

  /// Rate in paise per kg. Typed per quintal (100 kg) when that unit is chosen.
  int? get _ratePaise {
    final r = double.tryParse(_rate.text.trim());
    if (r == null || r <= 0) return null;
    final perKgRupees = _perQuintal ? r / 100 : r;
    return (perKgRupees * 100).round();
  }

  int? get _valuePaise => _allWeighed && _ratePaise != null ? (_netKg * _ratePaise!).round() : null;

  int get _paidPaise {
    final p = double.tryParse(_paid.text.trim());
    return p == null || p < 0 ? 0 : (p * 100).round();
  }

  Customer? get _matchedCustomer {
    final name = _customer.text.trim().toLowerCase();
    for (final c in _customers) {
      if (c.name.trim().toLowerCase() == name) return c;
    }
    return null;
  }

  List<String> get _customerSuggestions {
    final typed = _customer.text.trim().toLowerCase();
    if (typed.isEmpty || _matchedCustomer != null) return const [];
    return _customers.where((c) => c.name.toLowerCase().contains(typed)).map((c) => c.name).take(6).toList();
  }

  List<String> get _fieldSuggestions {
    final cu = _matchedCustomer;
    if (cu == null) return const [];
    return _fields.where((f) => f.customerId == cu.id).map((f) => f.name).toList();
  }

  // ------------------------------------------------------------ actions

  void _setBagCount(int n) {
    if (n < 1 || n > 500) return;
    setState(() {
      _weights = List<double?>.generate(n, (i) => i < _weights.length ? _weights[i] : null);
    });
  }

  Future<void> _openBag(int start) async {
    var index = start;
    while (index < _weights.length) {
      final ctrl = TextEditingController(text: _weights[index]?.toString() ?? '');
      final typed = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(trf('farm_bag_n_of', {'n': index + 1, 'total': _weights.length})),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
            decoration: const InputDecoration(suffixText: 'kg', hintText: '50.5'),
            onSubmitted: (v) => Navigator.pop(ctx, v),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('farm_done'))),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: Text(index + 1 < _weights.length ? tr('farm_save_next') : tr('common_save')),
            ),
          ],
        ),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => ctrl.dispose());
      if (typed == null) break;
      final kg = double.tryParse(typed.trim());
      if (kg == null || kg <= 0) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('farm_type_weight_err'))));
        break;
      }
      setState(() => _weights[index] = kg);
      index++;
    }
  }

  Future<void> _scanPaper() async {
    try {
      final text = await readPhotoText(camera: true);
      if (!mounted) return;
      final values = parseBagWeightText(text);
      setState(() {
        _pasteOpen = true;
        _paste.text = values.join(', ');
        _note = values.isEmpty
            ? tr('farm_scan_none')
            : trf('farm_scan_found', {'n': values.length});
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  void _fillFromList() {
    final lot = newLot(id: 'tmp', lotNumber: 'tmp', lotDate: _date, bagCount: _bagCount);
    final result = pasteBagWeights(lot, _paste.text);
    setState(() {
      _weights = [...result.lot.bagWeights];
      _note = result.problems.isEmpty ? trf('farm_filled_bags', {'n': _weighed}) : result.problems.first;
    });
  }

  Future<void> _pickDate() async {
    final picked = await pickDate(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: _today());
    if (picked != null) setState(() => _date = DateTime(picked.year, picked.month, picked.day));
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final entry = QuickEntry(
      customerName: _customer.text,
      customerMobile: _mobile.text,
      fieldName: _field.text,
      crop: _cropName,
      variety: _variety.text,
      lotNumber: _lotNo.text,
      lotDate: _date,
      bagWeights: _weights,
      deduction: _deduction,
      ratePerKgPaise: _ratePaise,
      paidPaise: _paidPaise,
    );
    final problem = await saveQuickEntry(_store, entry, newId: () => '${DateTime.now().microsecondsSinceEpoch}${_idCounter++}');
    if (problem == null) markDataChanged();
    if (!mounted) return;
    if (problem != null) {
      setState(() {
        _saving = false;
        _error = problem;
      });
      return;
    }
    final savedLotNo = int.tryParse(_lotNo.text.trim());
    setState(() {
      _saving = false;
      _weights = List<double?>.filled(_bagCount, null);
      _paid.clear();
      _paste.clear();
      _note = null;
      _lotNo.text = savedLotNo == null ? '' : '${savedLotNo + 1}';
    });
    await _loadKnown();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('farm_saved_next_lot'))));
  }

  // ------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final value = _valuePaise;
    final due = value == null ? null : value - _paidPaise;

    return Scaffold(
      bottomNavigationBar: _tabs.index != 0
          ? null
          : SafeArea(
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
                height: 56,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? tr('farm_saving') : tr('farm_save_lot'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          _switcher(),
          Expanded(
            child: TabBarView(
        controller: _tabs,
        physics: const NeverScrollableScrollPhysics(),
        children: [
      SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: _formCard(c, Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _section(1, tr('farm_sec_customer'), [
              OutlinedButton.icon(onPressed: _pickFarm, icon: const Icon(Icons.search), label: Text(tr('farm_choose_saved'))),
              const SizedBox(height: 10),
              TextField(
                controller: _customer,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr('farm_customer_name'), hintText: tr('farm_type_name')),
                onChanged: (_) => setState(() {}),
              ),
              if (_customerSuggestions.isNotEmpty)
                _chips(_customerSuggestions, (s) {
                  _customer.text = s;
                  setState(() {});
                }),
              if (_matchedCustomer == null && _customer.text.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _mobile,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(labelText: tr('farm_mobile_opt')),
                ),
              ],
            ]),
            _section(2, tr('farm_sec_field'), [
              TextField(
                controller: _field,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr('farm_field_name'), hintText: tr('farm_field_hint')),
                onChanged: (_) => setState(() {}),
              ),
              if (_fieldSuggestions.isNotEmpty)
                _chips(_fieldSuggestions, (s) {
                  _field.text = s;
                  setState(() {});
                }),
            ]),
            _section(3, tr('farm_sec_crop'), [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final crop in _cropChoices)
                    ChoiceChip(
                      label: Text(_cropLabel(crop), style: const TextStyle(fontSize: 15)),
                      selected: _crop == crop,
                      onSelected: (_) => setState(() => _crop = crop),
                    ),
                ],
              ),
              if (_crop == 'Other') ...[
                const SizedBox(height: 10),
                TextField(controller: _otherCrop, decoration: InputDecoration(labelText: tr('farm_crop_name')), onChanged: (_) => setState(() {})),
              ],
              const SizedBox(height: 10),
              TextField(controller: _variety, decoration: InputDecoration(labelText: tr('farm_variety_opt'), hintText: tr('farm_variety_hint'))),
            ]),
            _section(4, tr('farm_sec_lot_bags'), [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _lotNo,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: tr('farm_lot_number')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 18),
                      label: Text(_dayText(_date)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  IconButton.outlined(onPressed: () => _setBagCount(_bagCount - 1), icon: const Icon(Icons.remove)),
                  Expanded(
                    child: TextField(
                      controller: _bags,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                      decoration: InputDecoration(labelText: tr('farm_num_bags')),
                      onChanged: (_) {
                        final n = int.tryParse(_bags.text.trim());
                        if (n != null) _setBagCount(n);
                      },
                    ),
                  ),
                  IconButton.outlined(onPressed: () => _setBagCount(_bagCount + 1), icon: const Icon(Icons.add)),
                ],
              ),
            ]),
            _section(5, tr('farm_sec_weigh'), [
              Text(trf('farm_weighed_summary', {'done': _weighed, 'total': _bagCount, 'kg': _totalKg.toStringAsFixed(1)}), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.ink)),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: _bagCount == 0 ? 0 : _weighed / _bagCount, minHeight: 8, borderRadius: BorderRadius.circular(8)),
              const SizedBox(height: 12),
              Text(tr('farm_tap_bag_hint'), style: TextStyle(color: c.muted)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < _weights.length; i++)
                    InkWell(
                      key: ValueKey('bag-$i'),
                      onTap: () => _openBag(i),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 58,
                        height: 58,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _weights[i] == null ? c.raised : c.accentStart.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _weights[i] == null ? c.border : c.accentStart),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('${i + 1}', style: TextStyle(fontSize: 12, color: c.muted)),
                            Text(_weights[i] == null ? '-' : _weights[i]!.toStringAsFixed(1), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: c.ink)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => setState(() => _pasteOpen = !_pasteOpen),
                      icon: const Icon(Icons.keyboard_outlined),
                      label: Text(_pasteOpen ? tr('farm_hide_list') : tr('farm_type_all')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _scanPaper,
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: Text(tr('farm_scan_paper')),
                    ),
                  ),
                ],
              ),
              if (_pasteOpen) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _paste,
                  minLines: 3,
                  maxLines: 6,
                  decoration: InputDecoration(hintText: tr('farm_paste_hint')),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: _fillFromList, child: Text(tr('farm_fill_bags'))),
                ),
              ],
              if (_note != null) ...[
                const SizedBox(height: 8),
                Text(_note!, style: TextStyle(color: c.muted)),
              ],
            ]),
            _section(6, tr('farm_sec_deduction'), [
              Text(tr('farm_ded_intro'), style: TextStyle(color: c.muted)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in const [DeductionMethod.none, DeductionMethod.perBag, DeductionMethod.per100Kg, DeductionMethod.overLimit])
                    ChoiceChip(
                      label: Text(_dedLabel(m)),
                      selected: _dedMethod == m,
                      onSelected: (_) => setState(() => _dedMethod = m),
                    ),
                ],
              ),
              if (_dedMethod == DeductionMethod.perBag) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _dedBagKg,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: tr('farm_ded_bag_kg'), suffixText: 'kg'),
                  onChanged: (_) => setState(() {}),
                ),
              ],
              if (_dedMethod == DeductionMethod.per100Kg) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _dedPer100,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: tr('farm_ded_per100_field'), suffixText: 'kg'),
                  onChanged: (_) => setState(() {}),
                ),
              ],
              if (_dedMethod == DeductionMethod.overLimit) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _dedLimit,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: tr('farm_ded_heavier'), suffixText: 'kg'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _dedCut,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: tr('farm_ded_take_off'), suffixText: 'kg'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(tr('farm_ded_example'), style: TextStyle(color: c.muted, fontSize: 13)),
              ],
              if (_dedMethod != DeductionMethod.none && _weighed > 0) ...[
                const SizedBox(height: 12),
                _summaryRow(tr('farm_taken_off'), '${_deductionKg.toStringAsFixed(1)} kg'),
                const SizedBox(height: 6),
                _summaryRow(tr('farm_net_weight'), '${_netKg.toStringAsFixed(1)} kg'),
              ],
              if (_deductionProblem != null) ...[
                const SizedBox(height: 8),
                Text(_deductionProblem!, style: TextStyle(color: c.expense)),
              ],
            ]),
            _section(7, tr('farm_sec_price'), [
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(label: Text(tr('farm_per_kg')), selected: !_perQuintal, onSelected: (_) => setState(() => _perQuintal = false)),
                  ChoiceChip(label: Text(tr('farm_per_quintal')), selected: _perQuintal, onSelected: (_) => setState(() => _perQuintal = true)),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _rate,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: _perQuintal ? tr('farm_price_per_quintal') : tr('farm_price_per_kg')),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              _summaryRow(tr('farm_value_net'), value == null ? (_allWeighed ? tr('farm_enter_price') : tr('farm_after_weighed')) : _rs(value)),
              const SizedBox(height: 12),
              TextField(
                controller: _paid,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: tr('farm_paid_now_opt')),
                onChanged: (_) => setState(() {}),
              ),
              if (value != null) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ActionChip(label: Text(tr('farm_full')), onPressed: () => _setPaid(value)),
                    ActionChip(label: Text(tr('farm_half')), onPressed: () => _setPaid(value ~/ 2)),
                    ActionChip(label: Text(tr('farm_nothing_yet')), onPressed: () => _setPaid(0)),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              _summaryRow(tr('farm_still_receive'), due == null ? '-' : _rs(due < 0 ? 0 : due), strong: true),
            ]),
          ],
        )),
          ),
        ),
      ),
      const HarvestHistoryView(),
        ],
      ),
          ),
        ],
      ),
    );
  }

  /// Enter / History switch, shown under the Harvest tab.
  Widget _switcher() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: SegmentedButton<int>(
          segments: [ButtonSegment(value: 0, label: Text(tr('farm_enter_lot'))), ButtonSegment(value: 1, label: Text(tr('farm_history')))],
          selected: {_tabs.index},
          onSelectionChanged: (s) => _tabs.animateTo(s.first),
        ),
      );

  String _dedLabel(DeductionMethod m) => switch (m) {
        DeductionMethod.none => tr('farm_ded_none'),
        DeductionMethod.perBag => tr('farm_ded_each_bag'),
        DeductionMethod.per100Kg => tr('farm_ded_per100'),
        DeductionMethod.overLimit => tr('farm_ded_over_limit'),
        DeductionMethod.manual => tr('farm_ded_manual'),
      };

  /// The shown name of a crop. The usual crops are translated; a crop typed by the user is shown as typed.
  String _cropLabel(String crop) => switch (crop) {
        'Paddy' => tr('farm_crop_paddy'),
        'Cotton' => tr('farm_crop_cotton'),
        'Maize' => tr('farm_crop_maize'),
        'Groundnut' => tr('farm_crop_groundnut'),
        'Chilli' => tr('farm_crop_chilli'),
        'Sugarcane' => tr('farm_crop_sugarcane'),
        'Other' => tr('farm_crop_other'),
        _ => crop,
      };

  /// Fills the customer and field from a saved farm, so nothing has to be typed again.
  Future<void> _pickFarm() async {
    final farm = await showFarmPicker(context);
    if (farm == null) return;
    setState(() {
      _customer.text = farm.customer;
      _field.text = farm.field;
    });
  }

  void _setPaid(int paise) {
    _paid.text = (paise / 100).toStringAsFixed(2);
    setState(() {});
  }

  /// The whole harvest form in one card, so it reads as one form.
  Widget _formCard(MonovaColors c, Widget child) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
      child: child,
    );
  }

  /// One row of the form: the step's name on the left, its controls on the right. On a phone the name sits above them.
  Widget _section(int n, String title, List<Widget> children) {
    final c = context.monova;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.border))),
      child: LayoutBuilder(
        builder: (context, cons) {
          final label = Row(
            children: [
              CircleAvatar(radius: 12, backgroundColor: c.accentStart, child: Text('$n', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800))),
              const SizedBox(width: 8),
              Flexible(child: Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: c.ink))),
            ],
          );
          final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
          if (cons.maxWidth < 560) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [label, const SizedBox(height: 10), body]);
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 150, child: Padding(padding: const EdgeInsets.only(top: 12), child: label)),
              const SizedBox(width: 16),
              Expanded(child: body),
            ],
          );
        },
      ),
    );
  }

  Widget _chips(List<String> names, void Function(String) onTap) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [for (final n in names) ActionChip(label: Text(n), onPressed: () => onTap(n))],
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool strong = false}) {
    final c = context.monova;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(label, style: TextStyle(color: c.muted, fontSize: 15))),
        const SizedBox(width: 8),
        Flexible(child: Text(value, textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.w800, fontSize: strong ? 20 : 16, color: strong ? c.accentStart : c.ink))),
      ],
    );
  }

  String _rs(int paise) => '₹ ${(paise / 100).toStringAsFixed(2)}';
  String _dayText(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}
