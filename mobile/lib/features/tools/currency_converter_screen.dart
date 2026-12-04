import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/calc_ui.dart';
import '../../core/currency_calc.dart';
import '../../core/theme.dart';

/// Currency converter. Six rates come from the internet when the phone is online (ECB reference rates, daily).
/// The other currencies are rates typed here, in rupees per unit. Everything is kept on this phone, so the converter
/// still works offline with the last rates. Check rates against your bank before relying on them.
class CurrencyConverterScreen extends StatefulWidget {
  const CurrencyConverterScreen({super.key});

  @override
  State<CurrencyConverterScreen> createState() => _CurrencyConverterScreenState();
}

class _CurrencyConverterScreenState extends State<CurrencyConverterScreen> {
  final _amount = TextEditingController(text: '100');
  final _rateControllers = <String, TextEditingController>{};
  Map<String, double> _rates = {};
  String _from = 'USD';
  String _to = 'INR';
  bool _loaded = false;
  bool _updating = false;
  String? _onlineNote;

  static final _twoDecimals = NumberFormat('#,##,##0.00', 'en_IN');
  static final _rateDigits = NumberFormat('#,##,##0.####', 'en_IN');

  /// Online rates older than this are fetched again when the screen opens.
  static const _freshFor = Duration(hours: 12);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final saved = await CurrencyRateStore.load();
    final last = await CurrencyRateStore.lastOnline();
    if (!mounted) return;
    setState(() {
      _rates = saved;
      for (final entry in saved.entries) {
        _rateController(entry.key).text = _rateDigits.format(entry.value);
      }
      _loaded = true;
      _onlineNote = _describeOnline(last.date, last.fetchedAt);
    });
    final stale = last.fetchedAt == null || DateTime.now().difference(last.fetchedAt!) > _freshFor;
    if (stale) await _updateOnline(automatic: true);
  }

  /// Fetches the online rates and merges them. Typed rates for other currencies are kept.
  Future<void> _updateOnline({bool automatic = false}) async {
    if (_updating) return;
    setState(() => _updating = true);
    final result = await fetchOnlineRupees();
    if (!mounted) return;
    if (result == null) {
      setState(() {
        _updating = false;
        _onlineNote = automatic
            ? 'No internet right now. Using the rates saved on this phone.'
            : 'Could not reach the internet. Using the rates saved on this phone.';
      });
      return;
    }
    final now = DateTime.now();
    setState(() {
      _updating = false;
      _rates = {..._rates, ...result.rupees};
      for (final entry in result.rupees.entries) {
        _rateController(entry.key).text = _rateDigits.format(entry.value);
      }
      _onlineNote = _describeOnline(result.date, now);
    });
    await CurrencyRateStore.save(_rates);
    await CurrencyRateStore.saveOnline(date: result.date, fetchedAt: now);
  }

  String _describeOnline(String? date, DateTime? fetchedAt) {
    if (fetchedAt == null) return 'Online rates not fetched yet. Tap Update online rates.';
    final when = date == null ? '' : ' for $date';
    return 'Online rates$when, from the European Central Bank via snapdata. Fetched on this phone. '
        'Updated online: USD, EUR, GBP, AED, SGD and JPY.';
  }

  TextEditingController _rateController(String code) => _rateControllers.putIfAbsent(code, TextEditingController.new);

  @override
  void dispose() {
    _amount.dispose();
    for (final c in _rateControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _setRate(String code, String text) {
    final parsed = double.tryParse(text.trim().replaceAll(',', ''));
    setState(() {
      if (parsed != null && parsed > 0) {
        _rates[code] = parsed;
      } else {
        _rates.remove(code);
      }
    });
    CurrencyRateStore.save(_rates);
  }

  void _swap() => setState(() {
        final t = _from;
        _from = _to;
        _to = t;
      });

  String _name(String code) => currencies.firstWhere((c) => c.$1 == code).$2;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', '')) ?? 0;
    final converted = convertAmount(amount, _from, _to, _rates);
    final oneFrom = convertAmount(1, _from, _to, _rates);
    final oneTo = convertAmount(1, _to, _from, _rates);
    final missing = [
      if (rupeesFor(_from, _rates) == null) _from,
      if (rupeesFor(_to, _rates) == null) _to,
    ];

    return CalcPage(
      title: 'Currency converter',
      children: [
        CalcHeroTile(
          label: '${_name(_from)} to ${_name(_to)}',
          value: converted == null ? 'Type the rate' : '${_twoDecimals.format(converted)} $_to',
        ),
        if (converted == null)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'Type the rate for ${missing.join(' and ')} in the rates card below.',
              style: TextStyle(color: c.expense, fontWeight: FontWeight.w600),
            ),
          ),
        const SizedBox(height: 4),
        CalcBigInput(controller: _amount, label: 'Amount in $_from', prefix: '', onChanged: () => setState(() {})),
        const SizedBox(height: 12),
        CalcCard(
          child: Row(
            children: [
              Expanded(child: _CodeDropdown(label: 'From', value: _from, onChanged: (v) => setState(() => _from = v))),
              IconButton(
                tooltip: 'Swap',
                onPressed: _swap,
                icon: Icon(Icons.swap_horiz_rounded, color: c.accentStart),
              ),
              Expanded(child: _CodeDropdown(label: 'To', value: _to, onChanged: (v) => setState(() => _to = v))),
            ],
          ),
        ),
        if (oneFrom != null && oneTo != null)
          CalcStatGrid(items: [
            ('1 $_from', '${_rateDigits.format(oneFrom)} $_to'),
            ('1 $_to', '${_rateDigits.format(oneTo)} $_from'),
          ]),
        const SizedBox(height: 12),
        CalcCard(
          title: 'Your rates, in rupees for one unit',
          child: !_loaded
              ? const Padding(padding: EdgeInsets.all(8), child: Center(child: CircularProgressIndicator()))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_onlineNote != null)
                      Text(_onlineNote!, style: TextStyle(color: c.muted, fontSize: 12, height: 1.4)),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _updating ? null : () => _updateOnline(),
                      icon: _updating
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.cloud_download_outlined, size: 18),
                      label: Text(_updating ? 'Updating…' : 'Update online rates'),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Other currencies have no online rate. Type today\'s rate from your bank. Rupee is 1.',
                      style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
                    ),
                    const SizedBox(height: 8),
                    for (final entry in currencies)
                      if (entry.$1 != 'INR')
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text('${entry.$1}  ${entry.$2}', style: TextStyle(color: c.ink, fontWeight: FontWeight.w600)),
                              ),
                              SizedBox(
                                width: 130,
                                child: TextField(
                                  key: ValueKey('rate-${entry.$1}'),
                                  controller: _rateController(entry.$1),
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(prefixText: '₹ ', isDense: true, hintText: 'rate'),
                                  onChanged: (v) => _setRate(entry.$1, v),
                                ),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _CodeDropdown extends StatelessWidget {
  const _CodeDropdown({required this.label, required this.value, required this.onChanged});

  final String label;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      key: ValueKey('$label-$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, isDense: true),
      items: [
        for (final c in currencies) DropdownMenuItem(value: c.$1, child: Text('${c.$1}  ${c.$2}', overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}
