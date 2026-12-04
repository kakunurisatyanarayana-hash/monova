import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/calc_ui.dart';
import '../../core/currency_calc.dart';
import '../../core/theme.dart';

/// Currency converter for every currency the provider publishes. Rates come online once a day when the phone is
/// connected and are kept on the phone, so the converter works offline with the last rates. Any rate can be typed
/// to override the online one. Rates are credited to ExchangeRate-API.
class CurrencyConverterScreen extends StatefulWidget {
  const CurrencyConverterScreen({super.key});

  @override
  State<CurrencyConverterScreen> createState() => _CurrencyConverterScreenState();
}

class _CurrencyConverterScreenState extends State<CurrencyConverterScreen> {
  final _amount = TextEditingController(text: '100');
  final _search = TextEditingController();

  Map<String, double> _online = {};
  Map<String, double> _typed = {};
  String? _onlineDate;
  DateTime? _fetchedAt;
  String _from = 'USD';
  String _to = 'INR';
  bool _loaded = false;
  bool _updating = false;
  String? _note;

  static final _twoDecimals = NumberFormat('#,##,##0.00', 'en_IN');
  static final _rateDigits = NumberFormat('#,##,##0.####', 'en_IN');

  /// Online rates older than this are fetched again when the screen opens.
  static const _freshFor = Duration(hours: 12);

  Map<String, double> get _rates => effectiveRupees(_online, _typed);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final online = await CurrencyRateStore.loadOnline();
    final typed = await CurrencyRateStore.loadTyped();
    final last = await CurrencyRateStore.lastOnline();
    if (!mounted) return;
    setState(() {
      _online = online;
      _typed = typed;
      _onlineDate = last.date;
      _fetchedAt = last.fetchedAt;
      _loaded = true;
    });
    final stale = last.fetchedAt == null || DateTime.now().difference(last.fetchedAt!) > _freshFor;
    if (stale) await _updateOnline(automatic: true);
  }

  Future<void> _updateOnline({bool automatic = false}) async {
    if (_updating) return;
    setState(() => _updating = true);
    final result = await fetchOnlineRupees();
    if (!mounted) return;
    if (result == null) {
      setState(() {
        _updating = false;
        _note = _online.isEmpty
            ? 'No rates yet. Connect to the internet and tap Update, or type a rate.'
            : 'Could not reach the internet. Using the rates saved on this phone.';
      });
      return;
    }
    final now = DateTime.now();
    setState(() {
      _updating = false;
      _online = result.rupees;
      _onlineDate = result.date;
      _fetchedAt = now;
      _note = null;
    });
    await CurrencyRateStore.saveOnline(_online);
    await CurrencyRateStore.markOnline(date: result.date, fetchedAt: now);
  }

  void _setTyped(String code, double? rate) {
    setState(() {
      if (rate == null) {
        _typed.remove(code);
      } else {
        _typed[code] = rate;
      }
    });
    CurrencyRateStore.saveTyped(_typed);
  }

  void _swap() => setState(() {
        final t = _from;
        _from = _to;
        _to = t;
      });

  Future<void> _pick(bool from) async {
    final chosen = await showCurrencyPicker(context, from ? _from : _to, _rates);
    if (chosen != null) setState(() => from ? _from = chosen : _to = chosen);
  }

  Future<void> _typeRate(String code) async {
    final current = _typed[code] ?? _online[code];
    final controller = TextEditingController(text: current == null ? '' : _rateDigits.format(current));
    final result = await showDialog<_RateEdit>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Rate for ${currencyName(code)}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Rupees for one $code. Your typed rate is used instead of the online one.',
                style: TextStyle(color: context.monova.muted, fontSize: 13)),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(prefixText: '₹ ', labelText: 'Rupees per 1 $code'),
            ),
          ],
        ),
        actions: [
          if (_typed.containsKey(code))
            TextButton(onPressed: () => Navigator.pop(ctx, const _RateEdit.useOnline()), child: const Text('Use online rate')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(controller.text.trim().replaceAll(',', ''));
              Navigator.pop(ctx, v == null || v <= 0 ? null : _RateEdit.typed(v));
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return;
    _setTyped(code, result.useOnline ? null : result.rate);
  }

  String _ago(DateTime? at) {
    if (at == null) return 'never';
    final d = DateTime.now().difference(at);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes} min ago';
    if (d.inDays < 1) return '${d.inHours} h ago';
    return '${d.inDays} days ago';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final rates = _rates;
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', '')) ?? 0;
    final converted = convertAmount(amount, _from, _to, rates);
    final oneFrom = convertAmount(1, _from, _to, rates);
    final query = _search.text.trim().toLowerCase();
    final codes = [
      for (final code in allCurrencyCodes(_online.keys))
        if (code != 'INR' && (query.isEmpty || code.toLowerCase().contains(query) || currencyName(code).toLowerCase().contains(query))) code,
    ];

    return CalcPage(
      title: 'Currency converter',
      children: [
        _ConvertResult(
          amountLabel: '${_rateDigits.format(amount)} $_from',
          value: converted == null ? null : '${_twoDecimals.format(converted)} $_to',
          rateLine: oneFrom == null ? 'Rate needed: type it under All rates.' : '1 $_from = ${_rateDigits.format(oneFrom)} $_to',
        ),
        const SizedBox(height: 12),
        CalcBigInput(controller: _amount, label: 'Amount', prefix: '', onChanged: () => setState(() {})),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _CodeCard(label: 'From', code: _from, onTap: () => _pick(true))),
            const SizedBox(width: 8),
            IconButton.filledTonal(tooltip: 'Swap', onPressed: _swap, icon: const Icon(Icons.swap_horiz_rounded)),
            const SizedBox(width: 8),
            Expanded(child: _CodeCard(label: 'To', code: _to, onTap: () => _pick(false))),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
          child: Row(
            children: [
              Icon(_updating ? Icons.sync_rounded : Icons.cloud_done_outlined, color: c.accentStart),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _loaded
                      ? '${_onlineDate == null ? 'Online rates not fetched yet' : 'Rates for $_onlineDate'} · updated ${_ago(_fetchedAt)}\n$fxAttribution'
                      : 'Loading rates…',
                  style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
                ),
              ),
              TextButton(
                onPressed: _updating ? null : () => _updateOnline(),
                child: Text(_updating ? 'Updating…' : 'Update'),
              ),
            ],
          ),
        ),
        if (_note != null) ...[
          const SizedBox(height: 8),
          Text(_note!, style: TextStyle(color: c.expense, fontWeight: FontWeight.w600, fontSize: 13)),
        ],
        const SizedBox(height: 20),
        Text('All rates', style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 4),
        Text('Rupees for one unit. Tap a rate to type your own; typed rates are marked.',
            style: TextStyle(color: c.muted, fontSize: 12)),
        const SizedBox(height: 10),
        TextField(
          controller: _search,
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Search a currency'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        for (final code in codes)
          _RateRow(
            code: code,
            name: currencyName(code),
            rupees: rates[code],
            typed: _typed.containsKey(code),
            format: _rateDigits,
            onTap: () => _typeRate(code),
          ),
      ],
    );
  }
}

/// Result of a conversion, big and easy to read.
class _ConvertResult extends StatelessWidget {
  const _ConvertResult({required this.amountLabel, required this.value, required this.rateLine});

  final String amountLabel;
  final String? value;
  final String rateLine;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [c.accentStart, c.accentEnd]),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(amountLabel, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(
            value ?? '—',
            style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, height: 1.1),
          ),
          const SizedBox(height: 8),
          Text(rateLine, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// A currency chosen with a tap: big code, its name below.
class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.label, required this.code, required this.onTap});

  final String label;
  final String code;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Material(
      color: c.raised,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(code, style: TextStyle(color: c.ink, fontSize: 22, fontWeight: FontWeight.w800)),
              Text(currencyName(code), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

/// One currency in the All rates list: its rate in rupees, marked when it was typed by the user.
class _RateRow extends StatelessWidget {
  const _RateRow({
    required this.code,
    required this.name,
    required this.rupees,
    required this.typed,
    required this.format,
    required this.onTap,
  });

  final String code;
  final String name;
  final double? rupees;
  final bool typed;
  final NumberFormat format;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            SizedBox(width: 48, child: Text(code, style: TextStyle(color: c.ink, fontWeight: FontWeight.w800))),
            Expanded(child: Text(name, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted))),
            if (typed)
              Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: c.accentStart.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(99)),
                child: Text('typed', style: TextStyle(color: c.accentStart, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
            Text(
              rupees == null ? 'no rate' : '₹ ${format.format(rupees)}',
              style: TextStyle(color: rupees == null ? c.expense : c.ink, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// The dialog result: a typed rate, or a request to go back to the online rate.
class _RateEdit {
  const _RateEdit.typed(double this.rate) : useOnline = false;
  const _RateEdit.useOnline() : rate = null, useOnline = true;

  final double? rate;
  final bool useOnline;
}

/// A searchable list of every currency, with its rate. Returns the chosen code, or null.
Future<String?> showCurrencyPicker(BuildContext context, String current, Map<String, double> rates) {
  final search = TextEditingController();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setSheet) {
          final q = search.text.trim().toLowerCase();
          final codes = [
            for (final code in allCurrencyCodes(rates.keys))
              if (q.isEmpty || code.toLowerCase().contains(q) || currencyName(code).toLowerCase().contains(q)) code,
          ];
          return SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.8,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    controller: search,
                    autofocus: true,
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Search code or name'),
                    onChanged: (_) => setSheet(() {}),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: codes.length,
                    itemBuilder: (_, i) {
                      final code = codes[i];
                      final rupees = code == 'INR' ? 1.0 : rates[code];
                      return ListTile(
                        selected: code == current,
                        title: Text('$code  ${currencyName(code)}'),
                        trailing: Text(rupees == null ? 'no rate' : '₹ ${rupees.toStringAsFixed(2)}'),
                        onTap: () => Navigator.pop(ctx, code),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
