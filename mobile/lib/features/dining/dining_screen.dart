import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/business/dining.dart';
import '../../core/credit_ledger.dart';
import '../../core/local_store.dart';
import '../../core/format.dart';
import '../../core/input_rules.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../fees/fee_forms.dart' show rupeesToPaise;

part 'order_editor.dart';

String _money(int p) => money(p / 100);
String _method(Tender t) => switch (t) {
  Tender.cash => 'Cash',
  Tender.upi => 'UPI',
  Tender.card => 'Card',
  Tender.credit => 'Customer credit',
};
String _place(Ticket t) => t.table.isEmpty ? 'Counter' : 'Table ${t.table}';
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
      if (mounted)
        setState(() {
          all = list;
          tables = [for (final j in names) j['id'] as String];
          busy = false;
          failed = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          failed = true;
        });
    }
  }

  Future<void> _save(Future<void> Function() fn) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await fn();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not finish saving. Check the order before retrying.',
            ),
          ),
        );
    }
    if (mounted) await _load();
  }

  Future<void> _addTables() async {
    var count = 0;
    final n = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: const Text('Add tables'),
          content: TextField(
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: wholeNumberFormatters,
            decoration: InputDecoration(
              labelText: 'How many tables?',
              helperText: '1 to 100 · Starts at table ${tables.length + 1}',
            ),
            onChanged: (s) => update(() => count = int.tryParse(s) ?? 0),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: count < 1 || count > 100
                  ? null
                  : () => Navigator.pop(ctx, count),
              child: const Text('Add tables'),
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

  Future<void> _order(String table, [Ticket? ticket]) async {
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
      title: table.isEmpty ? 'Counter order' : 'Table $table',
      child: _OrderEditor(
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
    if (mounted && saved != null && !saved.open && !saved.pending)
      _receipt(saved);
  }

  void _receipt(Ticket t) {
    final text = [
      'Bill #${t.id.replaceFirst('sale-', '')}',
      _time(t.closed!),
      '${_place(t)} · ${t.guests} guests',
      if (t.customer.isNotEmpty) t.customer,
      '',
      for (final l in t.lines)
        '${l.name}\n${l.qty} × ${_money(l.price)}    ${_money(l.amount)}',
      '',
      'Total   ${_money(t.total)}',
      t.tender == Tender.credit
          ? 'On credit · Payment due'
          : 'Paid by ${_method(t.tender!)}',
    ].join('\n');
    FormSheet.show<void>(
      context,
      title: 'Bill details',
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
                if (mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Select and copy the receipt to share it.'),
                    ),
                  );
              }
            },
            label: const Text('Share bill'),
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
      appBar: AppBar(title: MonovaPageTitle(board ? 'Tables' : 'Billing')),
      body: busy
          ? const LoadingBox()
          : failed
          ? ErrorState(error: 'Orders could not be loaded', onRetry: _load)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 60),
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('Tables')),
                    ButtonSegment(value: false, label: Text('Billing')),
                  ],
                  selected: {board},
                  onSelectionChanged: (s) => setState(() => board = s.first),
                ),
                const SizedBox(height: 16),
                if (board) ...[
                  MonovaCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${tables.length - occupied.length} free  ·  ${occupied.length} occupied',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          '${occupied.values.fold<int>(0, (s, t) => s + t.guests)} guests seated',
                        ),
                        TextButton.icon(
                          onPressed: _addTables,
                          icon: const Icon(Icons.add),
                          label: const Text('Add tables'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (tables.isEmpty)
                    const Text(
                      'Add the tables in your dining room. Tap a free table to take an order.',
                    ),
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
                                      'Table $table',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    if (occupied[table] case final t?) ...[
                                      Text(
                                        t.pending
                                            ? 'Retry credit'
                                            : t.guests == 1
                                            ? '1 guest'
                                            : '${t.guests} guests',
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
                                        'Free',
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
                    label: const Text('New counter order'),
                  ),
                  if (open.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const SectionTitle('Open orders'),
                    for (final t in open)
                      ListTile(
                        title: Text('${_place(t)} · ${_money(t.total)}'),
                        subtitle: Text(
                          t.pending
                              ? 'Credit pending · Tap to retry'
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
                        const SectionTitle('Daily collections'),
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
                          'Billed · ${report.bills.length} bills',
                          report.billed,
                        ),
                        for (final t in Tender.values)
                          total(_method(t), report.amount(t)),
                        const Divider(),
                        total('Collected at checkout', report.collected),
                        const Text(
                          'Excludes credit sales and later repayments.',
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
