import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/business/dining.dart';
import '../../core/business/menu.dart';
import 'food_menu_screen.dart';
import '../../core/credit_ledger.dart';
import '../../core/local_store.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/input_rules.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../fees/fee_forms.dart' show rupeesToPaise;

part 'order_editor.dart';

String _rate(int n) =>
    n == 0 ? '' : (n / 100).toString().replaceFirst(RegExp(r'\.0$'), '');
List<String> _breakdown(BillAmounts a, {bool preview = false}) => [
  if (a.rates.ac > 0 || a.rates.gst > 0)
    '${tr('trade_base')}  ${_money(a.subtotal)}',
  if (a.rates.ac > 0)
    '${tr('trade_ac')} ${_rate(a.rates.ac)}%  ${_money(a.ac)}',
  if (a.rates.gst > 0) ...[
    '${tr('trade_taxable')}  ${_money(a.taxable)}',
    'CGST ${a.rates.gst / 200}%  ${_money(a.cgst)}',
    'SGST ${a.rates.gst / 200}%  ${_money(a.sgst)}',
  ],
  '${tr('fin_lc_total')}  ${_money(a.billed)}',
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
String _place(Ticket t) => t.pickup > 0
    ? '${tr('trade_takeaway')} #${t.pickup}'
    : t.table.isEmpty
    ? tr('trade_counter')
    : '${tr('trade_table')} ${t.table}';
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
  List<String> tables = [];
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
      final list = await DiningStore.load();
      final names = (await LocalStore.open()).readList(_tableKey, strict: true);
      if (mounted) {
        setState(() {
          all = list;
          tables = [for (final j in names) j['id'] as String];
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
      await fn();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('trade_failed'))));
      }
    }
    if (mounted) await _load();
  }

  Future<void> _addTables() async {
    var count = 0;
    final n = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          scrollable: true,
          title: Text(tr('trade_addTables')),
          content: TextField(
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: wholeNumberFormatters,
            decoration: InputDecoration(
              label: MonovaFieldLabel(tr('trade_count')),
              helperMaxLines: 3,
              helperText: '1-100 · ${tr('trade_table')} #${tables.length + 1}',
            ),
            onChanged: (s) => update(() => count = int.tryParse(s) ?? 0),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr('common_cancel')),
            ),
            FilledButton(
              onPressed: count < 1 || count > 100
                  ? null
                  : () => Navigator.pop(ctx, count),
              child: Text(tr('trade_addTables')),
            ),
          ],
        ),
      ),
    );
    if (n == null || !mounted) return;
    await _save(
      () async => (await LocalStore.open()).writeList(_tableKey, [
        for (var i = 1; i <= tables.length + n; i++) {'id': '$i'},
      ]),
    );
  }

  Future<void> _order(
    String table, [
    Ticket? ticket,
    bool takeaway = false,
  ]) async {
    final pickup =
        ticket?.pickup ??
        (takeaway
            ? all.fold<int>(0, (n, t) => n > t.pickup ? n : t.pickup) + 1
            : 0);
    if (ticket?.pending == true) {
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
          : '${tr('trade_table')} $table',
      child: _OrderEditor(
        pickup: pickup,
        table: table,
        initial: ticket,
        menu: menu.values.take(16).toList(),
      ),
    );
    if (!mounted || result == null) return;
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

  void _receipt(Ticket t) {
    final text = [
      '${tr('ledger_act_kind_bill')} #${t.id.replaceFirst('sale-', '')}',
      _time(t.closed!),
      if (t.pickup > 0)
        _place(t)
      else
        '${_place(t)} · ${tr('trade_guests')} ${t.guests}',
      if (t.customer.isNotEmpty) t.customer,
      '',
      for (final l in t.lines)
        '${l.name}\n${l.qty} × ${_money(l.price)}    ${_money(l.amount)}',
      '',
      ..._breakdown(t.amounts),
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
        actions: [IconButton(tooltip: tr('desk_title'), icon: const Icon(Icons.point_of_sale_outlined), onPressed: () => context.push('/register?desk=tables'))],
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
                if (board) ...[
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
                                      '${tr('trade_table')} $table',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    if (occupied[table] case final t?) ...[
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
                        title: Text('${_place(t)} · ${_money(t.total)}'),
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
                        if (report.bills.any((t) => t.charges.enabled))
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            title: Text(tr('trade_extras')),
                            children: [
                              total(
                                tr('trade_base'),
                                report.bills.fold<int>(
                                  0,
                                  (v, t) => v + t.amounts.subtotal,
                                ),
                              ),
                              total(
                                tr('trade_ac'),
                                report.bills.fold<int>(
                                  0,
                                  (v, t) => v + t.amounts.ac,
                                ),
                              ),
                              total(
                                'CGST',
                                report.bills.fold<int>(
                                  0,
                                  (v, t) => v + t.amounts.cgst,
                                ),
                              ),
                              total(
                                'SGST',
                                report.bills.fold<int>(
                                  0,
                                  (v, t) => v + t.amounts.sgst,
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
                      title: Text('${_place(t)} · ${_money(t.total)}'),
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
