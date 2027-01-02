import '../desk/live_host.dart';

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/business/dining.dart';
import '../../core/business/work_suggestions.dart';
import '../../core/business/menu.dart';
import 'food_menu_screen.dart';
import '../../core/credit_ledger.dart';
import '../../core/local_store.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/input_rules.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../fees/fee_forms.dart' show rupeesToPaise, FeeField, showFeeForm;

part 'order_editor.dart';
part 'pos.dart';

String _rate(int n) =>
    n == 0 ? '' : (n / 100).toString().replaceFirst(RegExp(r'\.0$'), '');
String _lineDetails(OrderLine l) => [
  if (l.code.isNotEmpty) 'HSN/SAC ${l.code}',
  if (l.gst != null) 'GST ${l.gst == 0 ? '0' : _rate(l.gst!)}%',
  if (l.discount > 0) "${tr('fee_discount')} −${_money(l.discount * l.qty)}",
].join(' · ');
List<String> _breakdown(
  BillAmounts a, {
  bool preview = false,
  bool groupOnly = false,
}) => [
  if (a.groups.isNotEmpty)
    for (final group in a.groups) ...[
      'GST ${group.rates.gst == 0 ? '0' : _rate(group.rates.gst)}%',
      if (group.rates.gst == 0 && group.rates.ac == 0)
        '${tr('trade_base')}  ${_money(group.subtotal)}',
      // A rate group has no tip. Only the outer bill prints the total.
      ..._breakdown(group, preview: preview, groupOnly: true),
    ]
  else ...[
    if (a.rates.ac > 0 || a.rates.gst > 0)
      '${tr('trade_base')}  ${_money(a.subtotal)}',
    if (a.rates.ac > 0)
      '${tr('trade_ac')} ${_rate(a.rates.ac)}%  ${_money(a.ac)}',
    if (a.rates.gst > 0) ...[
      if (a.rates.inclusive) tr('fin_gst_price_incl'),
      '${tr('trade_taxable')}  ${_money(a.taxable)}',
      if (a.rates.split == GstSplit.integrated)
        'IGST ${_rate(a.rates.gst)}%  ${_money(a.igst)}'
      else ...[
        'CGST ${a.rates.gst / 200}%  ${_money(a.cgst)}',
        if (a.rates.split == GstSplit.state)
          'SGST ${a.rates.gst / 200}%  ${_money(a.sgst)}'
        else
          'UTGST ${a.rates.gst / 200}%  ${_money(a.utgst)}',
      ],
    ],
  ],
  if (!groupOnly) '${tr('fin_lc_total')}  ${_money(a.billed)}',
  if (a.rates.tip > 0) ...[
    '${tr('trade_tip')} ${_rate(a.rates.tip)}%  ${_money(a.tip)}',
    '${preview ? '${tr('fin_lc_total')} + ${tr('trade_tip')}' : tr('trade_received')}  ${_money(a.received)}',
  ],
];
String _money(int p) => money(p / 100);
String _method(Tender t) => switch (t) {
  Tender.cash => tr('ledger_acc_type_cash'),
  Tender.upi => 'UPI',
  Tender.card => tr('shell_card'),
  Tender.credit => tr('trade_credit'),
};
String _place(Ticket t, [String? label]) => t.pickup > 0
    ? '${tr('trade_takeaway')} #${t.pickup}'
    : t.table.isEmpty
    ? tr('trade_counter')
    : '${tr('trade_table')} ${label ?? t.table}';
String _time(DateTime d) =>
    '${dayLabel(d)}  ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
const _tableKey = 'monova.dining.tables';

class DiningScreen extends StatefulWidget {
  const DiningScreen({super.key, this.tables = false});
  final bool tables;
  @override
  State<DiningScreen> createState() => _DiningScreenState();
}

class _DiningScreenState extends State<DiningScreen> {
  List<Ticket> all = [];
  Map<String, dynamic> shop = {};
  List<String> tables = [];
  Map<String, Map<String, dynamic>> settings = {};
  bool busy = true, failed = false;
  late bool board = widget.tables;
  DateTime day = DateTime.now();
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final live = isLive(context);
      final list = await inModule(context, DiningStore.load);
      if (!mounted) return;
      final names = await inModule(
        context,
        () async => (await LocalStore.open()).readList(_tableKey, strict: true),
      );
      final profile = await _loadProfile(live);
      if (mounted) {
        setState(() {
          shop = profile;
          all = list;
          tables = [for (final j in names) j['id'] as String];
          settings = {for (final j in names) j['id'] as String: j};
          busy = false;
          failed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
    }
  }

  Future<void> _save(Future<void> Function() fn) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await inModule(context, fn, write: true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('trade_failed'))));
      }
    }
    if (mounted) await _load();
  }

  String tableLabel(String id) {
    final row = settings[id];
    return [
      if ((row?['area'] ?? '').isNotEmpty) row!['area'],
      row?['name'] ?? id,
    ].join(' / ');
  }

  Future<void> _move(Ticket ticket) async {
    final choices = {
      for (final id in tables)
        if (!all.any((t) => t.table == id && (t.open || t.pending)) &&
            ticket.guests <= (settings[id]?['seats'] ?? 999))
          id: tableLabel(id),
    };
    if (choices.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("${tr('trade_free')}: 0")));
      return;
    }
    final result = await showFeeForm(
      context,
      title: tr('staff_move'),
      fields: [FeeField('to', tr('trade_table'), choices: choices)],
    );
    if (result == null || !mounted) return;
    await _save(
      () => DiningStore.save(
        Ticket.read({...ticket.json(), 'table': result['to']}),
      ),
    );
  }

  Future<void> _configure(String id, Ticket? ticket) async {
    final old = settings[id]!;
    final m = await showFeeForm(
      context,
      title: tr('trade_table'),
      fields: [
        FeeField('name', tr('trade_table'), initial: old['name'] ?? id),
        FeeField(
          'area',
          tr('prop_floor'),
          optional: true,
          initial: old['area'] ?? '',
        ),
        FeeField(
          'seats',
          tr('staff_seats'),
          optional: true,
          initial: old['seats']?.toString() ?? '',
        ),
      ],
    );
    if (!mounted || m == null) return;
    final seats = int.tryParse(m['seats']!);
    if ((m['seats']!.isNotEmpty &&
            (seats == null || seats < (ticket?.guests ?? 1) || seats > 999)) ||
        settings.values.any(
          (r) =>
              r['id'] != id &&
              (r['name'] ?? r['id']).toString().toLowerCase() ==
                  m['name']!.toLowerCase() &&
              (r['area'] ?? '').toString().toLowerCase() ==
                  m['area']!.toLowerCase(),
        )) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('trade_check'))));
      return;
    }
    await _save(
      () async => (await LocalStore.open()).writeList(_tableKey, [
        for (final r in settings.values)
          if (r['id'] == id)
            {
              'id': id,
              if (old['code'] != null) 'code': old['code'],
              'name': m['name'],
              'area': m['area'],
              'seats': ?seats,
            }
          else
            r,
      ]),
    );
  }

  Future<void> _addTables() async {
    final m = await showFeeForm(
      context,
      title: tr('trade_addTables'),
      fields: [
        FeeField('count', tr('trade_count')),
        FeeField('area', tr('prop_floor'), optional: true),
        FeeField('seats', tr('staff_seats'), optional: true),
        FeeField(
          'first',
          '${tr('trade_table')} #',
          initial: '${tables.length + 1}',
        ),
      ],
    );
    if (!mounted || m == null) return;
    final n = int.tryParse(m['count']!) ?? 0,
        first = int.tryParse(m['first']!) ?? 0,
        seats = int.tryParse(m['seats']!);
    if (n < 1 ||
        n > 100 ||
        first < 1 ||
        first > 999999 ||
        (m['seats']!.isNotEmpty &&
            (seats == null || seats < 1 || seats > 999)) ||
        settings.values.any((r) {
          final name = int.tryParse(r['name'] ?? r['id']);
          return (r['area'] ?? '').toString().toLowerCase() ==
                  m['area']!.toLowerCase() &&
              name != null &&
              name >= first &&
              name < first + n;
        })) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('trade_check'))));
      return;
    }
    await _save(
      () async => (await LocalStore.open()).writeList(_tableKey, [
        ...settings.values,
        for (var i = 0; i < n; i++)
          {
            'id': '${tables.length + 1 + i}',
            'name': '${first + i}',
            'area': m['area'],
            'seats': ?seats,
            'code': _newCode(),
          },
      ]),
    );
  }

  Future<void> _seatParty() async {
    int? guests;
    final size = await FormSheet.show<int>(
      context,
      title: tr('trade_tables'),
      child: StatefulBuilder(
        builder: (sheet, refresh) => Column(
          children: [
            TextField(
              autofocus: true,
              keyboardType: TextInputType.number,
              maxLength: 3,
              decoration: InputDecoration(labelText: tr('trade_guests')),
              onChanged: (value) =>
                  refresh(() => guests = int.tryParse(value.trim())),
              onSubmitted: (_) {
                if ((guests ?? 0) > 0) Navigator.pop(sheet, guests);
              },
            ),
            FilledButton(
              onPressed: (guests ?? 0) > 0
                  ? () => Navigator.pop(sheet, guests)
                  : null,
              child: Text(tr('trade_find_table')),
            ),
          ],
        ),
      ),
    );
    if (size == null || !mounted) return;
    final options = fittingTables(settings, {
      for (final t in all)
        if (t.open || t.pending) t.table,
    }, size);
    if (options.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "${tr('trade_free')} · ${tr('staff_seats')} ≥ $size · 0",
          ),
        ),
      );
      return;
    }
    final picked = await FormSheet.show<String>(
      context,
      title: "${tr('trade_guests')} · $size",
      child: Builder(
        builder: (sheet) => Column(
          children: [
            for (final id in options)
              ListTile(
                leading: Icon(
                  id == options.first
                      ? Icons.star_outline
                      : Icons.table_restaurant_outlined,
                ),
                title: Text(tableLabel(id)),
                subtitle: Text(
                  "${tr('staff_seats')} · ${settings[id]!['seats']}",
                ),
                onTap: () => Navigator.pop(sheet, id),
              ),
          ],
        ),
      ),
    );
    if (!mounted || picked == null) return;
    if (!fittingTables(settings, {
      for (final t in all)
        if (t.open || t.pending) t.table,
    }, size).contains(picked)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('trade_retry'))));
      return;
    }
    await _order(picked, null, false, size);
  }

  Future<void> _order(
    String table, [
    Ticket? ticket,
    bool takeaway = false,
    int partySize = 1,
  ]) async {
    final pickup =
        ticket?.pickup ??
        (takeaway
            ? all.fold<int>(0, (n, t) => n > t.pickup ? n : t.pickup) + 1
            : 0);
    if (ticket?.pending == true) {
      if (isLive(context)) return;
      await _save(() => DiningStore.postCredit(ticket!));
      return;
    }
    final menu = <String, OrderLine>{};
    for (final t in all) {
      for (final line in t.lines) {
        menu.putIfAbsent(line.name.toLowerCase(), () => line);
      }
    }
    final result = await FormSheet.show<Ticket>(
      context,
      title: pickup > 0
          ? '${tr('trade_takeaway')} #$pickup'
          : table.isEmpty
          ? tr('trade_new')
          : '${tr('trade_table')} ${tableLabel(table)}',
      child: _OrderEditor(
        partySize: partySize,
        pickup: pickup,
        shop: shop,
        team: isLive(context) ? TeamSession.instance.module?.store.org : null,
        location: table.isEmpty ? '' : tableLabel(table),
        refs: all.map((e) => e.paymentRef).toSet(),
        table: table,
        initial: ticket,
        seats: settings[table]?['seats'],
        live: isLive(context),
        menu: menu.values.take(16).toList(),
      ),
    );
    if (!mounted || result == null) return;
    if (isLive(context) && result.tender == Tender.credit) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('trade_failed'))));
      return;
    }
    await _save(
      () => result.lines.isEmpty
          ? DiningStore.cancel(result.id)
          : DiningStore.save(result),
    );
    final saved = all.where((t) => t.id == result.id).firstOrNull;
    if (mounted && saved != null && !saved.open && !saved.pending) {
      _receipt(saved);
    }
  }

  Future<void> _returnItems(Ticket ticket) async {
    final left = DiningStore.available(ticket, all);
    final m = await showFeeForm(
      context,
      title: tr('biz_credit'),
      fields: [
        for (final (i, q) in left.indexed)
          if (q > 0)
            FeeField(
              '$i',
              '${ticket.lines[i].name} · ${tr('trade_qty')} (1–$q)',
              optional: true,
            ),
        FeeField('why', tr('fee_reason')),
      ],
    );
    if (m == null || !mounted) {
      return;
    }
    final quantities = <String, int>{
      for (final e in m.entries)
        if (e.key != 'why' && e.value.isNotEmpty)
          e.key: int.tryParse(e.value) ?? 0,
    };
    if (quantities.isEmpty ||
        quantities.entries.any(
          (e) => e.value < 1 || e.value > left[int.parse(e.key)],
        )) {
      _warn();
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(tr('biz_credit')),
        content: Text(
          [
            for (final e in quantities.entries)
              '${ticket.lines[int.parse(e.key)].name} × ${e.value}',
            tr('biz_refund'),
          ].join('\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('common_cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('common_save')),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) {
      return;
    }
    await _save(
      () =>
          DiningStore.refund(ticket.id, quantities, m['why']!, DateTime.now()),
    );
  }

  void _receipt(Ticket t) {
    final text = [
      if (t.business.isNotEmpty) t.business,
      if ((t.invoice['address'] ?? '').isNotEmpty) t.invoice['address']!,
      for (final key in ['buyer', 'addressBuyer', 'buyerGSTIN', 'place'])
        if ((t.invoice[key] ?? '').isNotEmpty)
          "${switch (key) {
            'buyer' => tr('biz_buyer'),
            'addressBuyer' => tr('biz_address'),
            'place' => tr('biz_place'),
            _ => 'GSTIN',
          }} · ${t.invoice[key]}",
      if (t.gstin.isNotEmpty) 'GSTIN ${t.gstin}',
      if (t.providerId.isNotEmpty) 'Razorpay · ${t.providerId}',
      if (t.paymentRef.isNotEmpty) 'UPI ${t.payee} · RRN ${t.paymentRef}',
      "${tr(t.isReturn ? 'biz_credit' : 'ledger_act_kind_bill')} #${t.serial.isEmpty ? t.id.replaceFirst('sale-', '') : t.serial}",
      if (t.isReturn) ...[t.originalNumber, t.reason],
      _time(t.closed!),
      if (t.isReturn)
        tr('biz_credit')
      else if (t.pickup > 0)
        _place(t, tableLabel(t.table))
      else
        '${_place(t, t.location.isEmpty ? tableLabel(t.table) : t.location)} · ${tr('trade_guests')} ${t.guests}',
      if (t.customer.isNotEmpty) t.customer,
      '',
      for (final l in t.lines)
        '${l.name} ${_lineDetails(l)}\n${l.qty} × ${_money(l.price)}    ${_money(l.amount)}',
      '',
      if (t.isReturn) ...[
        for (final k in ['cgst', 'sgst', 'utgst', 'igst'])
          if (t.delta[k] != 0) '${k.toUpperCase()} ${_money(-t.delta[k]!)}',
        "${tr('trade_taxable')} ${_money(-t.delta['taxableSales']!)}",
        "${tr('fin_lc_total')} ${_money(t.total)}",
        _method(t.tender!),
      ] else
        ..._breakdown(t.amounts),
      if (!t.isReturn)
        t.tender == Tender.credit
            ? tr('trade_credit')
            : '${tr('fee_paid')} · ${_method(t.tender!)}',
    ].join('\n');
    FormSheet.show<void>(
      context,
      title: tr('ledger_led_bill_details'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SelectableText(text),
          _printButton(context, text),
          if (!t.isReturn &&
              t.tender != Tender.credit &&
              DiningStore.available(t, all).any((q) => q > 0))
            Builder(
              builder: (ctx) => TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _returnItems(t);
                },
                child: Text(tr('biz_credit')),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.share_outlined),
            onPressed: () async {
              try {
                await SharePlus.instance.share(ShareParams(text: text));
              } catch (_) {
                if (mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(tr('trade_retry'))));
                }
              }
            },
            label: Text(tr('trade_share')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final open = all.where((t) => t.open || t.pending).toList();
    final occupied = {
      for (final t in open)
        if (t.table.isNotEmpty) t.table: t,
    };
    final report = DiningDay(all, day);
    final c = context.monova;
    Widget total(String label, int value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        children: [
          Text(label),
          Text(
            _money(value),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: tr('desk_title'),
            icon: const Icon(Icons.point_of_sale_outlined),
            onPressed: () => context.push('/register?desk=tables'),
          ),
        ],
        title: MonovaPageTitle(
          board ? tr('trade_tables') : tr('trade_billing'),
        ),
      ),
      body: busy
          ? const LoadingBox()
          : failed
          ? ErrorState(error: tr('trade_load'), onRetry: _load)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 60),
              children: [
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: true, label: Text(tr('trade_tables'))),
                    ButtonSegment(
                      value: false,
                      label: Text(tr('trade_billing')),
                    ),
                  ],
                  selected: {board},
                  onSelectionChanged: (s) => setState(() => board = s.first),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const FoodMenuScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.restaurant_menu),
                  label: Text("${tr('trade_menu')} · ${tr('trade_scanMenu')}"),
                ),
                const SizedBox(height: 12),
                if (!isLive(context) || TeamSession.instance.role == 'owner')
                  TextButton.icon(
                    onPressed: _profile,
                    icon: const Icon(Icons.storefront),
                    label: Text(shop['name'] ?? 'UPI · GSTIN'),
                  ),
                if (board) ...[
                  if (tables.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: _scanTable,
                      icon: const Icon(Icons.qr_code_scanner),
                      label: Text("QR · ${tr('trade_table')}"),
                    ),
                  MonovaCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${tables.length - occupied.length} ${tr('trade_free')}  ·  ${occupied.length} ${tr('trade_busy')}',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          '${occupied.values.fold<int>(0, (s, t) => s + t.guests)} ${tr('trade_guests')}',
                        ),
                        TextButton.icon(
                          onPressed: _addTables,
                          icon: const Icon(Icons.add),
                          label: Text(tr('trade_addTables')),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (settings.values.any((row) => row['seats'] is int))
                    OutlinedButton.icon(
                      onPressed: _seatParty,
                      icon: const Icon(Icons.group_outlined),
                      label: Text(
                        tr('trade_find_table'),
                      ),
                    ),
                  if (tables.isNotEmpty && occupied.length < tables.length)
                    Text(tr('trade_choose')),
                  LayoutBuilder(
                    builder: (context, box) {
                      final cols =
                          (box.maxWidth /
                                  MediaQuery.textScalerOf(context).scale(140))
                              .floor()
                              .clamp(1, 6);
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final table in tables)
                            SizedBox(
                              width: (box.maxWidth - 10 * (cols - 1)) / cols,
                              child: MonovaCard(
                                onTap: () => _order(table, occupied[table]),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${tr('trade_table')} ${settings[table]?['name'] ?? table}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    if ((settings[table]?['area'] ?? '')
                                        .isNotEmpty)
                                      Text(settings[table]!['area']),
                                    if (settings[table]?['seats'] != null)
                                      Text(
                                        "${tr('staff_seats')} ${settings[table]!['seats']}",
                                      ),
                                    IconButton(
                                      tooltip: 'QR',
                                      icon: const Icon(Icons.qr_code),
                                      onPressed: () => _tableQr(table),
                                    ),
                                    IconButton(
                                      tooltip: tr('voice_edit'),
                                      icon: const Icon(Icons.edit_outlined),
                                      onPressed: () =>
                                          _configure(table, occupied[table]),
                                    ),
                                    if (occupied[table] case final t?) ...[
                                      if (t.open && !t.pending)
                                        IconButton(
                                          icon: const Icon(Icons.swap_horiz),
                                          tooltip: tr('staff_move'),
                                          onPressed: () => _move(t),
                                        ),
                                      Text(
                                        t.pending
                                            ? tr('trade_retry')
                                            : '${tr('trade_guests')} · ${t.guests}',
                                      ),
                                      Text(
                                        _money(t.total),
                                        style: TextStyle(
                                          color: c.accentStart,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ] else ...[
                                      const Icon(
                                        Icons.table_restaurant_outlined,
                                        size: 18,
                                      ),
                                      Text(
                                        tr('trade_free'),
                                        style: TextStyle(color: c.income),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ] else ...[
                  FilledButton.icon(
                    onPressed: () => _order(''),
                    icon: const Icon(Icons.add),
                    label: Text(tr('trade_new')),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _order('', null, true),
                    icon: const Icon(Icons.takeout_dining_outlined),
                    label: Text(tr('trade_takeaway')),
                  ),
                  if (open.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    SectionTitle(tr('trade_open')),
                    for (final t in open)
                      ListTile(
                        title: Text(
                          '${_place(t, tableLabel(t.table))} · ${_money(t.total)}',
                        ),
                        subtitle: Text(
                          t.pending
                              ? '${tr('trade_credit')} · ${tr('trade_retry')}'
                              : t.lines
                                    .map((l) => '${l.qty} × ${l.name}')
                                    .join(', '),
                        ),
                        onTap: () => _order(t.table, t),
                      ),
                  ],
                  const SizedBox(height: 16),
                  MonovaCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SectionTitle(tr('trade_daily')),
                        TextButton.icon(
                          onPressed: () async {
                            final d = await showDatePicker(
                              context: context,
                              initialDate: day,
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now(),
                            );
                            if (d != null && mounted) setState(() => day = d);
                          },
                          icon: const Icon(Icons.calendar_today_outlined),
                          label: Text(dayLabel(day)),
                        ),
                        total(
                          '${tr('ledger_led_bills')} · ${report.bills.length}',
                          report.billed,
                        ),
                        for (final t in Tender.values)
                          total(_method(t), report.amount(t)),
                        const Divider(),
                        total(tr('trade_paid'), report.collected),
                        if (report.tips > 0) ...[
                          total(tr('trade_tip'), report.tips),
                          for (final method in [
                            Tender.cash,
                            Tender.upi,
                            Tender.card,
                          ])
                            if (report.tipsFor(method) > 0)
                              total(
                                '${_method(method)} + ${tr('trade_tip')}',
                                report.amount(method) + report.tipsFor(method),
                              ),
                          total(
                            tr('trade_received'),
                            report.collected + report.tips,
                          ),
                        ],
                        if (report.bills.any(
                          (t) =>
                              t.isReturn ||
                              t.charges.enabled ||
                              t.amounts.taxableItems,
                        ))
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            title: Text(tr('trade_extras')),
                            children: [
                              total(
                                tr('trade_base'),
                                report.bills.fold<int>(
                                  0,
                                  (v, t) =>
                                      v +
                                      t.amount('subtotal', t.amounts.subtotal),
                                ),
                              ),
                              total(
                                tr('trade_ac'),
                                report.bills.fold<int>(
                                  0,
                                  (v, t) => v + t.amount('ac', t.amounts.ac),
                                ),
                              ),
                              total(
                                tr('trade_taxable'),
                                report.bills
                                    .where(
                                      (t) =>
                                          t.isReturn || t.amounts.taxableItems,
                                    )
                                    .fold<int>(
                                      0,
                                      (s, t) =>
                                          s +
                                          t.amount(
                                            'taxableSales',
                                            t.amounts.taxableSales,
                                          ),
                                    ),
                              ),
                              if (report.bills.any(
                                (t) => t.amount('igst', t.amounts.igst) != 0,
                              ))
                                total(
                                  'IGST',
                                  report.bills.fold<int>(
                                    0,
                                    (s, t) =>
                                        s + t.amount('igst', t.amounts.igst),
                                  ),
                                ),
                              if (report.bills.any(
                                (t) => t.amount('utgst', t.amounts.utgst) != 0,
                              ))
                                total(
                                  'UTGST',
                                  report.bills.fold<int>(
                                    0,
                                    (s, t) =>
                                        s + t.amount('utgst', t.amounts.utgst),
                                  ),
                                ),
                              total(
                                'CGST',
                                report.bills.fold<int>(
                                  0,
                                  (v, t) =>
                                      v + t.amount('cgst', t.amounts.cgst),
                                ),
                              ),
                              total(
                                'SGST',
                                report.bills.fold<int>(
                                  0,
                                  (v, t) =>
                                      v + t.amount('sgst', t.amounts.sgst),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  for (final t in report.bills)
                    ListTile(
                      onTap: () => _receipt(t),
                      title: Text(
                        '${t.isReturn ? tr('biz_credit') : _place(t, tableLabel(t.table))} ${t.serial} · ${_money(t.total)}',
                      ),
                      subtitle: Text(
                        '${_method(t.tender!)} · ${_time(t.closed!)}${t.customer.isEmpty ? '' : ' · ${t.customer}'}',
                      ),
                      trailing: const Icon(Icons.receipt_long_outlined),
                    ),
                ],
              ],
            ),
    );
  }
}
