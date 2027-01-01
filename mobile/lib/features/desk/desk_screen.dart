import '../../core/data_revision.dart';
import 'dart:convert';

import '../../core/business/live_module.dart';
import 'live_host.dart';

import 'package:flutter/foundation.dart' show mapEquals;

import '../../core/business/register_links.dart';

import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/business/operations.dart';
import '../../core/business/dining.dart';
import '../../core/business/menu.dart';
import '../../core/fees/fee_store.dart';
import '../../core/property_store.dart';
import '../../core/cloud.dart';
import '../../core/i18n.dart';
import '../../core/format.dart';
import '../../core/entry_store.dart';
import '../../shared/product_scan.dart';
import '../../core/widgets.dart';
import '../../core/ui/page_title.dart';

String _price(int n) => money(n / 100);
final _random = Random.secure();
String _id() => List.generate(
  18,
  (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();
String _title(Desk d) => tr('desk_${d.name}');
String _verb(Task t) => tr('desk_${t.name}');
const _icons = [
  Icons.inventory_2_outlined,
  Icons.school_outlined,
  Icons.restaurant_outlined,
  Icons.bed_outlined,
];

class DeskScreen extends StatefulWidget {
  const DeskScreen({super.key, this.initial = Desk.stock});
  final Desk initial;
  @override
  State<DeskScreen> createState() => _DeskState();
}

class _DeskState extends State<DeskScreen> {
  final _search = TextEditingController();
  void _refreshLocal() {
    if (!mounted || owner != null) return;
    setState(() => stream = store.watch());
  }

  late Desk section = widget.initial;
  @override
  void initState() {
    super.initState();
    dataRevision.addListener(_refreshLocal);
    final team = TeamSession.instance;
    if (team.module?.store.desk == section) {
      switchTo(section, team: team.module!.store.owner, access: team.role!);
    }
  }

  String? owner;
  String role = 'owner';
  String get search => _search.text.trim().toLowerCase();
  bool saving = false;
  late DeskStore store = DeskStore(section);
  late Stream<DeskBook> stream = store.watch();
  late DateTime date = DateTime.now();
  StreamSubscription<User?>? auth;
  @override
  void dispose() {
    dataRevision.removeListener(_refreshLocal);
    _search.dispose();
    auth?.cancel();
    super.dispose();
  }

  void switchTo(Desk d, {String? team, String access = 'owner'}) {
    if (team == null && TeamSession.instance.module?.store.desk == section) {
      TeamSession.instance.leave();
    }
    auth?.cancel();
    auth = null;
    if (team != null) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      auth = FirebaseAuth.instance.authStateChanges().listen((user) {
        if (mounted && owner == team && (user == null || user.uid != uid)) {
          switchTo(section);
        }
      });
    }
    setState(() {
      owner = team;
      role = access;
      section = d;
      _search.clear();
      date = DateTime.now();
      store = DeskStore(d, owner: team);
      stream = store.watch();
    });
  }

  void message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> team() async {
    if (!cloudReady ||
        FirebaseAuth.instance.currentUser?.emailVerified != true) {
      await context.push('/owner-account');
      if (!mounted) return;
      if (!cloudReady ||
          FirebaseAuth.instance.currentUser?.emailVerified != true) {
        message(tr('sign_in'));
        return;
      }
    }
    final user = FirebaseAuth.instance.currentUser!;
    final choice =
        await FormSheet.show<({String uid, Desk desk, String access})>(
          context,
          title: tr('desk_team'),
          child: _Team(user.uid, section),
        );
    if (!mounted ||
        choice == null ||
        FirebaseAuth.instance.currentUser?.uid != user.uid) {
      return;
    }
    switchTo(choice.desk, team: choice.uid, access: choice.access);
  }

  Future<void> record(Task task, DeskBook book, [DeskEvent? prior]) async {
    if (saving || role == 'viewer') return;
    final source = store;
    final id = _id();
    final actor = source.actor;
    final draft = await FormSheet.show<DeskEvent>(
      context,
      title: _verb(task),
      child: _Editor(source, task, prior, book, actor, id),
    );
    if (!mounted || draft == null || source != store) return;
    setState(() => saving = true);
    try {
      await source.save(draft);
      if (!mounted || source != store) return;
      if (!source.shared) {
        setState(() => stream = source.watch());
      }
      message('${_verb(task)} · ${draft.label} · #${id.substring(0, 10)}');
    } catch (e) {
      message(
        e is StateError && e.message == 'stale'
            ? tr('bridge_retry')
            : tr('trade_load'),
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shared = owner != null;
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(tr('desk_title')),
        actions: [
          if (shared)
            IconButton(
              tooltip: tr('desk_local'),
              onPressed: saving ? null : () => switchTo(section),
              icon: const Icon(Icons.phone_android),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  child: Column(
                    children: [
                      if (role != 'owner')
                        Text(_title(section))
                      else if (MediaQuery.sizeOf(context).width < 680 ||
                          MediaQuery.textScalerOf(context).scale(14) > 17)
                        DropdownButton<Desk>(
                          isExpanded: true,
                          value: section,
                          itemHeight: null,
                          onChanged: saving
                              ? null
                              : (d) {
                                  if (d != null && d != section) {
                                    switchTo(d, team: owner);
                                  }
                                },
                          items: [
                            for (final d in Desk.values)
                              DropdownMenuItem(
                                value: d,
                                child: Row(
                                  children: [
                                    Icon(_icons[d.index], size: 20),
                                    const SizedBox(width: 10),
                                    Expanded(child: Text(_title(d))),
                                  ],
                                ),
                              ),
                          ],
                        )
                      else
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final d in Desk.values)
                              ChoiceChip(
                                label: Text(_title(d)),
                                avatar: Icon(_icons[d.index], size: 16),
                                selected: d == section,
                                showCheckmark: false,
                                onSelected: saving
                                    ? null
                                    : (_) => switchTo(d, team: owner),
                              ),
                          ],
                        ),
                      Row(
                        children: [
                          Icon(
                            shared ? Icons.cloud_outlined : Icons.phone_android,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: ListenableBuilder(
                              listenable: TeamSession.instance,
                              builder: (context, _) {
                                final session = TeamSession.instance;
                                final active = session.module?.store;
                                final current =
                                    shared &&
                                        active?.owner == owner &&
                                        active?.desk == section
                                    ? session.role ?? 'viewer'
                                    : role;
                                return Text(
                                  shared
                                      ? '${tr('bridge_shared')} · ${tr('bridge_$current')} · ${owner!.substring(0, min(8, owner!.length))}'
                                      : tr('desk_local'),
                                  style: Theme.of(context).textTheme.bodySmall,
                                );
                              },
                            ),
                          ),
                          Flexible(
                            child: TextButton.icon(
                              onPressed: saving ? null : team,
                              icon: const Icon(
                                Icons.group_add_outlined,
                                size: 17,
                              ),
                              label: Text(tr('desk_team')),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: StreamBuilder<DeskBook>(
                    key: ObjectKey(store),
                    stream: stream,
                    builder: (ctx, s) {
                      if (s.hasError) {
                        return Center(
                          child: TextButton.icon(
                            icon: const Icon(Icons.refresh),
                            onPressed: () =>
                                switchTo(section, team: owner, access: role),
                            label: Text(
                              '${tr('trade_load')} ${tr('trade_retry')}',
                            ),
                          ),
                        );
                      }
                      if (!s.hasData) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const CircularProgressIndicator(),
                              if (shared) Text(tr('bridge_shared')),
                            ],
                          ),
                        );
                      }
                      return ListenableBuilder(
                        listenable: TeamSession.instance,
                        builder: (_, child) => content(s.requireData),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget content(DeskBook b) {
    final can = role != 'viewer' && !saving;
    final list =
        b.heads.values
            .where((e) => e.label.toLowerCase().contains(search))
            .toList()
          ..sort((a, b) => a.label.compareTo(b.label));
    final day = b.day(date).toList();
    final counts = day.where((e) => e.task == Task.count);
    final cash = b.total(date, Pay.cash);
    final total = cash + b.total(date, Pay.upi) + b.total(date, Pay.card);
    final today = DateUtils.isSameDay(date, DateTime.now());
    final active = TeamSession.instance.module?.store;
    final live =
        owner != null && active?.desk == section && active?.owner == owner;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
      children: [
        if (owner != null) _LivePanel(store, role, key: ObjectKey(store)),
        if (live) ...[
          if (b.events.isNotEmpty)
            ExpansionTile(
              title: Text(tr('nav_activity')),
              subtitle: Text(tr('bridge_reference')),
              children: [for (final e in day) history(e)],
            ),
        ] else ...[
          if (saving) const LinearProgressIndicator(),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    children: [
                      TextButton.icon(
                        icon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 17,
                        ),
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: context,
                            firstDate: DateTime(2000),
                            lastDate: DateTime.now(),
                            initialDate: date,
                          );
                          if (d != null && mounted) setState(() => date = d);
                        },
                        label: Text(dayLabel(date)),
                      ),
                      Text(
                        '${tr('desk_net')}  ${_price(total)}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 20,
                    runSpacing: 8,
                    children: [
                      for (final p in Pay.values.skip(1))
                        Text('${_status(p.name)}  ${_price(b.total(date, p))}'),
                    ],
                  ),
                  if (counts.isNotEmpty)
                    Text(
                      '${tr('desk_count')} ${_price(counts.first.amount)} · ${tr('bridge_diff')} ${_price(counts.first.amount - cash)}',
                    ),
                  if (can && today)
                    TextButton.icon(
                      onPressed: () => record(Task.count, b),
                      icon: const Icon(Icons.calculate_outlined),
                      label: Text(_verb(Task.count)),
                    ),
                ],
              ),
            ),
          ),
          if (owner == null)
            ValueListenableBuilder<int>(
              valueListenable: dataRevision,
              builder: (_, version, _) => _OriginalSummary(
                section,
                date,
                key: ValueKey(version),
              ),
            )
          else
            _LinkedRecords(
              store,
              role == 'owner',
              b,
              message,
              key: ObjectKey(store),
            ),
          if (today) ...[
            if (can)
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final t in firstTasks(section))
                    FilledButton.icon(
                      icon: const Icon(Icons.add),
                      label: Text(
                        t == Task.arrive ? tr('desk_walkin') : _verb(t),
                      ),
                      onPressed: () => record(t, b),
                    ),
                ],
              ),
            if (b.heads.isNotEmpty) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  labelText: tr('prop_map_search'),
                  suffixIcon: _search.text.isEmpty ? null : IconButton(
                    tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
                    onPressed: () => setState(_search.clear),
                    icon: const Icon(Icons.clear),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
            if (b.heads.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(tr('desk_hint_${section.name}')),
              ),
            if (list.isEmpty && search.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(tr('ledger_vault_no_match')),
              ),
            for (final e in list)
              Card(
                key: ValueKey(e.key),
                child: ExpansionTile(
                  title: Text(e.label),
                  subtitle: Text(switch (section) {
                    Desk.stock =>
                      '${tr('desk_stock')} · ${e.balance}  ·  ${tr('bridge_sold')} ${e.paid}',
                    Desk.fees =>
                      '${tr('fin_loans_due')} ${_price(e.balance)} · ${tr('fee_paid')} ${_price(e.paid)}',
                    Desk.tables => '${_status(e.state)} · ${_price(e.balance)}',
                    Desk.rooms =>
                      '${_status(e.state)} ${e.state == 'free' ? '' : e.note}',
                  }),
                  children: [
                    if (can)
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final t in e.next)
                              OutlinedButton(
                                onPressed: () => record(t, b, e),
                                child: Text(_verb(t)),
                              ),
                          ],
                        ),
                      ),
                    for (final row
                        in b.events.where((r) => r.key == e.key).take(12))
                      history(row),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 12),
          Text(
            '${tr('nav_activity')} · ${day.length}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final e in day) history(e),
        ],
      ],
    );
  }

  Widget history(DeskEvent e) {
    final time = TimeOfDay.fromDateTime(e.time).format(context);
    final receipt =
        '${_verb(e.task)} · ${e.label}\n${dayLabel(e.time)} $time\n#${e.id}\n${e.note}\n${e.units > 0 ? '${tr('trade_qty')} ${e.units} · ' : ''}${e.pay == Pay.none ? '' : _status(e.pay.name)} ${_price(e.amount)}';
    return ListTile(
      title: Text('${_verb(e.task)} · ${e.label}'),
      subtitle: Text(
        '$time · #${e.id.substring(0, 10)} · ${e.actor == 'device' ? tr('desk_local') : e.actor}\n${e.note.isEmpty ? '' : '${e.note} · '}${e.units > 0 ? '${tr('trade_qty')} ${e.units} · ' : ''}${e.pay == Pay.none ? '' : _status(e.pay.name)} ${_price(e.amount)}',
      ),
      trailing: IconButton(
        tooltip: tr('prop_copy'),
        icon: const Icon(Icons.copy_outlined),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: receipt));
          message(
            tr('ledger_vault_copied')
                .replaceAll('{what}', tr('doc_name_receipt')),
          );
        },
      ),
    );
  }
}

class _Editor extends StatefulWidget {
  const _Editor(
    this.store,
    this.task,
    this.prior,
    this.book,
    this.actor,
    this.id,
  );
  final DeskStore store;
  final Task task;
  final DeskEvent? prior;
  final DeskBook book;
  final String actor, id;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  Task get task => widget.task;
  Desk get desk => widget.store.desk;
  final name = TextEditingController(),
      note = TextEditingController(),
      amount = TextEditingController(),
      qty = TextEditingController(text: '1');
  Pay method = Pay.cash;
  String? error;
  late final Future<Map<String, int>> options = _options();
  Future<Map<String, int>> _options() async {
    if (widget.store.shared) return {};
    if (desk == Desk.fees) {
      final now = DateTime.now();
      return {
        for (final plan in await FeeStore.loadPlans())
          for (final s in plan.students)
            '${plan.name} · ${s.displayName} · ${s.id}': plan
                .summaryFor(s.id, now)
                .outstandingPaise,
      };
    }
    if (desk == Desk.rooms) {
      final book = await PropertyStore.load();
      return {
        for (final r in book.rooms)
          if (!r.archived &&
              snapshotRoom(r, book.tenancies, DateTime.now()).status ==
                  RoomStatus.available)
            '${book.propertyById(r.propertyId)?.name ?? ''} · ${r.number}': 0,
      };
    }
    if (desk == Desk.stock) {
      return {
        for (final item in await EntryStore.loadPurchases())
          if (item.name.trim().isNotEmpty) item.name: 0,
      };
    }
    if (desk == Desk.tables) {
      return {
        for (final line in await FoodMenuStore.load()) line.name: line.price,
      };
    }
    return {};
  }

  @override
  void initState() {
    super.initState();
    name.text = widget.prior?.label ?? '';
    if (task == Task.count) name.text = '${tr('bridge_cash')} · ${widget.id}';
    if (task == Task.collect || task == Task.checkout) {
      amount.text = (widget.prior!.balance / 100).toStringAsFixed(2);
    }
    if (task == Task.arrive) note.text = widget.prior?.note ?? '';
  }

  @override
  void dispose() {
    for (final c in [name, note, amount, qty]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get priced =>
      ![Task.cancel, Task.serve, Task.arrive, Task.reserve].contains(task);
  void submit() {
    try {
      final label = name.text.trim();
      final prior = widget.prior;
      if (prior == null && widget.book.heads.containsKey(resourceKey(label))) {
        setState(() => error = tr('bridge_duplicate'));
        return;
      }
      final next = change(
        desk: desk,
        label: label,
        task: task,
        id: widget.id,
        actor: widget.actor,
        now: DateTime.now(),
        previous: prior,
        units: desk == Desk.stock && task != Task.count
            ? int.tryParse(qty.text) ?? -1
            : 0,
        amount: priced ? readPaise(amount.text) ?? -1 : 0,
        pay: task == Task.count
            ? Pay.cash
            : needsPayment(task)
            ? method
            : Pay.none,
        note: note.text,
      );
      Navigator.pop(context, next);
    } on StateError catch (e) {
      setState(
        () => error = switch (e.message) {
          'limit' => tr('trade_limit'),
          'note' => tr('ledger_led_reason_req_dlg'),
          _ => tr('bridge_check'),
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final counting = task == Task.count;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!counting &&
            (widget.prior == null || task == Task.order) &&
            !widget.store.shared)
          FutureBuilder<Map<String, int>>(
            future: options,
            builder: (context, s) {
              if (s.hasError) return Text(tr('trade_load'));
              if (!s.hasData || s.data!.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  decoration: InputDecoration(labelText: tr('ux_from_records')),
                  items: [
                    for (final key in s.data!.keys)
                      DropdownMenuItem(
                        value: key,
                        child: Text(key, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    if (desk == Desk.tables) {
                      note.text = v;
                    } else {
                      name.text = v;
                    }
                    if (s.data![v]! > 0) {
                      amount.text = (s.data![v]! / 100).toStringAsFixed(2);
                    }
                  },
                ),
              );
            },
          ),
        if (!counting) ...[
          if (widget.prior != null)
            Text(name.text, style: Theme.of(context).textTheme.titleMedium)
          else
            TextField(
              controller: name,
              maxLength: 100,
              decoration: InputDecoration(
                suffixIcon: desk == Desk.stock
                    ? ProductScanButton(controller: name)
                    : null,
                labelText: switch (desk) {
                  Desk.stock => "${tr('ledger_purchases_item')} / SKU",
                  Desk.fees => "${tr('fee_group_class')} · ${tr('trade_roll')}",
                  Desk.tables => tr('trade_table'),
                  Desk.rooms => tr('prop_room_word'),
                },
              ),
            ),
          if (desk == Desk.stock)
            TextField(
              controller: qty,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr('trade_qty')),
            ),
        ],
        if (priced)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: TextField(
              controller: amount,
              readOnly: task == Task.checkout,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: counting
                    ? tr('bridge_drawer')
                    : tr('fin_bill_total_amount'),
                prefixText: '₹ ',
              ),
            ),
          ),
        if (needsPayment(task))
          Wrap(
            spacing: 8,
            children: [
              for (final p in Pay.values.skip(1))
                ChoiceChip(
                  label: Text(_status(p.name)),
                  selected: p == method,
                  onSelected: (_) => setState(() => method = p),
                ),
            ],
          ),
        const SizedBox(height: 10),
        TextField(
          controller: note,
          maxLength: 300,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: switch (task) {
              Task.order =>
                "${tr('ledger_purchases_item')} · ${tr('trade_qty')}",
              Task.reserve || Task.arrive =>
                "${tr('prop_checkin_date')} / ${tr('prop_checkout_date')}",
              Task.refund || Task.cancel => tr('ledger_led_reason_req_dlg'),
              Task.receive || Task.vendorReturn =>
                "${tr('ws_vendor')} / ${tr('doc_name_receipt')}",
              _ => tr('ledger_led_note_opt'),
            },
          ),
        ),
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        FilledButton(onPressed: submit, child: Text(tr('common_save'))),
      ],
    );
  }
}

class _OriginalSummary extends StatefulWidget {
  const _OriginalSummary(this.desk, this.date, {super.key});
  final Desk desk;
  final DateTime date;
  @override
  State<_OriginalSummary> createState() => _Summary();
}

class _Summary extends State<_OriginalSummary> {
  late Future<String> details = read();
  @override
  void didUpdateWidget(_OriginalSummary oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.desk != widget.desk || oldWidget.date != widget.date) {
      details = read();
    }
  }

  Future<String> read() async {
    final date = widget.date;
    switch (widget.desk) {
      case Desk.fees:
        final plans = await FeeStore.loadPlans();
        final received = plans
            .expand((p) => p.payments)
            .where((p) => DateUtils.isSameDay(p.date, date))
            .fold<int>(0, (s, p) => s + p.paise);
        final refunds = plans
            .expand((p) => p.refunds)
            .where((p) => DateUtils.isSameDay(p.at.toLocal(), date))
            .fold<int>(0, (s, p) => s + p.paise);
        return '${tr('fee_payments')} ${_price(received)} · ${tr('actv_refunds')} ${_price(refunds)} · ${tr('desk_net')} ${_price(received - refunds)}';
      case Desk.tables:
        final d = DiningDay(await DiningStore.load(), date);
        return '${tr('bridge_cash')} ${_price(d.amount(Tender.cash) + d.tipsFor(Tender.cash))} · UPI ${_price(d.amount(Tender.upi) + d.tipsFor(Tender.upi))} · ${tr('shell_card')} ${_price(d.amount(Tender.card) + d.tipsFor(Tender.card))} · ${tr('trade_credit')} ${_price(d.amount(Tender.credit))}';
      case Desk.rooms:
        return tr('ledger_svc_sec_property');
      case Desk.stock:
        return tr('ledger_purchases_title');
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: details,
    builder: (context, s) => ListTile(
      title: Text(s.hasError ? tr('trade_load') : s.data ?? '…'),
      subtitle: Text(tr('bridge_reference')),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        await context.push(switch (widget.desk) {
          Desk.stock => '/purchases',
          Desk.rooms => '/property',
          Desk.fees => '/fees',
          Desk.tables => '/billing',
        });
        if (mounted) {
          final updated = read();
          setState(() => details = updated);
        }
      },
    ),
  );
}

class _Team extends StatefulWidget {
  const _Team(this.uid, this.section);
  final String uid;
  final Desk section;
  @override
  State<_Team> createState() => _TeamState();
}

class _TeamState extends State<_Team> {
  final input = TextEditingController();
  String role = 'viewer';
  String? error;
  bool working = false;
  bool liveAccess = false;
  late Desk area = widget.section;
  late final members = FirebaseFirestore.instance
      .collection('businessDesks')
      .doc(widget.uid)
      .collection('members')
      .snapshots(includeMetadataChanges: true);
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> apply(bool join) async {
    final uid = input.text.trim();
    if (!RegExp(r'^[A-Za-z0-9_-]{8,128}$').hasMatch(uid) || uid == widget.uid) {
      setState(() => error = tr('bridge_id'));
      return;
    }
    setState(() {
      working = true;
      error = null;
    });
    try {
      final org = FirebaseFirestore.instance
          .collection('businessDesks')
          .doc(join ? uid : widget.uid);
      final member = org.collection('members').doc(join ? widget.uid : uid);
      if (join) {
        final data = (await member.get(const GetOptions(source: Source.server)))
            .data();
        if (data == null || data['role'] == 'revoked') {
          throw StateError('no access');
        }
        if (mounted) {
          Navigator.pop(context, (
            uid: uid,
            desk: Desk.values.byName(data['section']),
            access: data['role'] as String,
          ));
        }
      } else {
        await member.set({
          'section': area.name,
          'role': role,
          'live': liveAccess && role != 'revoked',
          'at': FieldValue.serverTimestamp(),
        });
        if (mounted) {
          setState(() => error = '${tr('ux_saved')} · ${tr('bridge_$role')}');
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = tr('bridge_retry'));
      }
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(tr('bridge_notice')),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(tr('bridge_myid')),
        subtitle: SelectableText(widget.uid),
        trailing: IconButton(
          icon: const Icon(Icons.copy),
          onPressed: () => Clipboard.setData(ClipboardData(text: widget.uid)),
        ),
      ),
      FilledButton(
        onPressed: working
            ? null
            : () => Navigator.pop(context, (
                uid: widget.uid,
                desk: widget.section,
                access: 'owner',
              )),
        child: Text(tr('bridge_shared')),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: input,
        enabled: !working,
        onChanged: (_) => setState(() => liveAccess = false),
        decoration: InputDecoration(labelText: tr('bridge_id')),
      ),
      OutlinedButton(
        onPressed: working ? null : () => apply(true),
        child: Text(tr('bridge_join')),
      ),
      const Divider(),
      Text(tr('bridge_staff')),
      DropdownButton<Desk>(
        isExpanded: true,
        value: area,
        items: [
          for (final d in Desk.values)
            DropdownMenuItem(value: d, child: Text(_title(d))),
        ],
        onChanged: working ? null : (d) => setState(() => area = d!),
      ),
      Wrap(
        spacing: 6,
        children: [
          for (final r in ['viewer', 'operator', 'revoked'])
            ChoiceChip(
              label: Text(tr('bridge_$r')),
              selected: role == r,
              onSelected: working ? null : (_) => setState(() => role = r),
            ),
        ],
      ),
      CheckboxListTile(
        value: liveAccess,
        onChanged: working ? null : (v) => setState(() => liveAccess = v!),
        title: Text(tr('live_title')),
        subtitle: Text(tr('live_warning')),
      ),
      OutlinedButton(
        onPressed: working ? null : () => apply(false),
        child: Text(tr('prop_save_changes')),
      ),
      if (error != null) Text(error!),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: members,
        builder: (context, snapshot) {
          final result = snapshot.data;
          if (result == null || result.metadata.isFromCache) {
            return const SizedBox.shrink();
          }
          return Column(
            children: [
              for (final member in result.docs)
                ListTile(
                  title: Text(member.id),
                  subtitle: Text(
                    '${_title(Desk.values.byName(member.get("section")))} · ${tr("bridge_${member.get('role')}")}',
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: working
                      ? null
                      : () => setState(() {
                          input.text = member.id;
                          role = member.get('role');
                          liveAccess = member.data()['live'] == true;
                          area = Desk.values.byName(member.get('section'));
                          error = null;
                        }),
                ),
            ],
          );
        },
      ),
    ],
  );
}

String _status(String id) => switch (id) {
  'cash' => tr('bridge_cash'),
  'card' => tr('shell_card'),
  'upi' => 'UPI',
  'credit' => tr('trade_credit'),
  'free' => tr('cprop_room_available'),
  'reserved' => tr('cprop_room_reserved'),
  'occupied' => tr('trade_busy'),
  'served' => tr('bridge_served'),
  'open' => tr('prop_v_open'),
  _ => id,
};

class _LinkedRecords extends StatefulWidget {
  const _LinkedRecords(
    this.store,
    this.isOwner,
    this.book,
    this.report, {
    super.key,
  });
  final DeskStore store;
  final bool isOwner;
  final DeskBook book;
  final ValueChanged<String> report;
  @override
  State<_LinkedRecords> createState() => _LinkedRecordsState();
}

class _LinkedRecordsState extends State<_LinkedRecords> {
  late final stream = widget.store.linked();
  bool busy = false;
  String filter = '';
  String info(SourceRow row) => _rowInfo(widget.store.desk, row);
  Future<void> choose(List<SourceRow> current) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final store = widget.store;
      final rows = await originals(store.desk);
      final device = await DeskStore(store.desk).local();
      final local = pendingRegisterEvents(device, widget.book, store.owner!);
      if (!mounted) return;
      final existing = {for (final r in current) r.id: r};
      final changed = rows
          .where((r) => !mapEquals(r.fields, existing[r.id]?.fields))
          .toList();
      final selected = <String>{};
      bool history = false;
      final approved = await FormSheet.show<bool>(
        context,
        title: tr('set_sync_now'),
        child: StatefulBuilder(
          builder: (ctx, update) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr('bridge_notice')),
              Text(tr('bridge_reference')),
              if (local.events.isNotEmpty)
                ExpansionTile(
                  title: Text(tr('desk_local')),
                  children: [
                    CheckboxListTile(
                      value: history,
                      onChanged: (v) => update(() => history = v!),
                      title: Text(
                        '${tr('nav_activity')} · ${local.events.length}',
                      ),
                      subtitle: Text(tr('bridge_history')),
                    ),
                    for (final e in local.events)
                      ListTile(
                        title: Text('${e.label} · ${_verb(e.task)}'),
                        subtitle: Text(
                          '${dayLabel(e.time)} · ${_price(e.amount)} · ${e.note}',
                        ),
                      ),
                  ],
                ),
              if (changed.isEmpty) Text(tr('bridge_current')),
              for (final r in changed)
                CheckboxListTile(
                  value: selected.contains(r.id),
                  onChanged: (v) => update(() {
                    if (v!) {
                      selected.add(r.id);
                    } else {
                      selected.remove(r.id);
                    }
                  }),
                  title: Text(r.label),
                  subtitle: Text(info(r)),
                ),
              FilledButton(
                onPressed: selected.isEmpty && !history
                    ? null
                    : () => Navigator.pop(ctx, true),
                child: Text(tr('set_sync_now')),
              ),
            ],
          ),
        ),
      );
      if (!mounted || approved != true) return;
      var n = 0;
      if (history) n += await store.transfer(local.events);
      for (final row in changed.where((r) => selected.contains(r.id))) {
        if (!mounted) return;
        if (await store.publish(existing[row.id], row)) n++;
      }
      if (mounted) widget.report('${tr('ux_saved')} · $n');
    } catch (_) {
      if (mounted) widget.report(tr('bridge_retry'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> unlink(SourceRow r) async {
    final approved = await FormSheet.show<bool>(
      context,
      title: tr('bridge_unlink'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(r.label),
          Text(info(r)),
          FilledButton(
            onPressed: () =>
                Navigator.of(context, rootNavigator: true).pop(true),
            child: Text(tr('bridge_unlink')),
          ),
        ],
      ),
    );
    if (!mounted || approved != true) return;
    try {
      await widget.store.publish(r, null);
    } catch (_) {
      if (mounted) widget.report(tr('bridge_retry'));
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<SourceRow>>(
    stream: stream,
    builder: (ctx, s) {
      if (s.hasError) return Text(tr('trade_load'));
      if (!s.hasData) return const LinearProgressIndicator();
      final rows = s.requireData;
      return Column(
        children: [
          if (widget.isOwner)
            OutlinedButton.icon(
              onPressed: busy ? null : () => choose(rows),
              icon: const Icon(Icons.sync),
              label: Text(tr('bridge_link')),
            ),
          if (busy) const LinearProgressIndicator(),
          if (rows.isNotEmpty)
            ExpansionTile(
              title: Text('${tr('rem_linked')} · ${rows.length}'),
              subtitle: Text(tr('bridge_reference')),
              children: [
                TextField(
                  decoration: InputDecoration(labelText: tr('prop_map_search')),
                  onChanged: (v) =>
                      setState(() => filter = v.trim().toLowerCase()),
                ),
                for (final r in rows.where(
                  (r) => r.label.toLowerCase().contains(filter),
                ))
                  ListTile(
                    title: Text(r.label),
                    subtitle: Text(info(r)),
                    trailing: widget.isOwner
                        ? IconButton(
                            onPressed: busy ? null : () => unlink(r),
                            tooltip: tr('bridge_unlink'),
                            icon: const Icon(Icons.link_off),
                          )
                        : null,
                  ),
              ],
            ),
        ],
      );
    },
  );
}

String _rowInfo(Desk desk, SourceRow row) {
  switch (desk) {
    case Desk.fees:
      return "${tr('fin_loans_due')} ${_price(row.value)} · ${tr('fee_paid')} ${_price(row.other)}";
    case Desk.tables:
      return "${_status(row.status)} · ${_price(row.value)} · ${tr('trade_guests')} ${row.other}";
    case Desk.rooms:
      return "${roomStatusLabel(RoomStatus.values.byName(row.status))} · ${tr('cprop_room_available')} ${row.value}/${row.other}";
    case Desk.stock:
      return "${_price(row.value)} · ${dayLabel(DateTime.fromMillisecondsSinceEpoch(row.other))}";
  }
}

class _LivePanel extends StatefulWidget {
  const _LivePanel(this.store, this.role, {super.key});
  final DeskStore store;
  final String role;
  @override
  State<_LivePanel> createState() => _LivePanelState();
}

class _LivePanelState extends State<_LivePanel> {
  bool busy = false;
  String? error;
  final team = TeamSession.instance;
  Future<void> connect() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final module = LiveModule(widget.store);
      final snapshot = await module.ref.get(
        const GetOptions(source: Source.server),
      );
      if (!mounted) return;
      if (!snapshot.exists) {
        if (widget.role != 'owner') throw StateError('missing');
        final selected = await FormSheet.show<bool>(
          context,
          title: tr('live_title'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _title(widget.store.desk),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(tr('live_warning')),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () =>
                    Navigator.of(context, rootNavigator: true).pop(true),
                child: Text(tr('live_import')),
              ),
              OutlinedButton(
                onPressed: () =>
                    Navigator.of(context, rootNavigator: true).pop(false),
                child: Text(tr('live_empty')),
              ),
              TextButton(
                onPressed: () =>
                    Navigator.of(context, rootNavigator: true).pop(),
                child: Text(tr('common_cancel')),
              ),
            ],
          ),
        );
        if (!mounted || selected == null) return;
        final seed = await ModuleVersion.seed(
          widget.store.desk,
          includeDevice: selected,
        );
        if (!mounted) return;
        await module.commit(seed);
      }
      if (mounted) team.attach(module);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = tr(
            e is StateError && e.message == 'limit'
                ? 'trade_limit'
                : 'bridge_retry',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: team,
    builder: (ctx, _) {
      final active =
          team.module?.store.owner == widget.store.owner &&
          team.module?.store.desk == widget.store.desk;
      final version = team.version;
      if (!active || team.error != null) {
        return Column(
          children: [
            OutlinedButton.icon(
              onPressed: busy ? null : connect,
              icon: const Icon(Icons.sync),
              label: Text(tr('live_title')),
            ),
            if (busy) const LinearProgressIndicator(),
            if (error != null || team.error != null)
              Text(error ?? tr('bridge_retry')),
          ],
        );
      }
      if (version == null) return const LinearProgressIndicator();
      return _LiveRows(version, team.role ?? 'viewer', key: ObjectKey(version));
    },
  );
}

class _LiveRows extends StatefulWidget {
  const _LiveRows(this.version, this.role, {super.key});
  final ModuleVersion version;
  final String role;
  @override
  State<_LiveRows> createState() => _LiveRowsState();
}

class _LiveRowsState extends State<_LiveRows> {
  late final rows = widget.version.preview();
  String query = '';
  Future<void> open([SourceRow? row]) async {
    final ids = row == null
        ? null
        : jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(row.id))))
              as List;
    final route = switch (widget.version.desk) {
      Desk.stock => '/purchases',
      Desk.fees =>
        ids == null
            ? '/fees'
            : '/fees/${Uri.encodeComponent(ids.first)}/student/${Uri.encodeComponent(ids.last)}',
      Desk.tables => '/tables',
      Desk.rooms =>
        ids == null
            ? '/property'
            : '/property/${Uri.encodeComponent(ids.first)}?room=${Uri.encodeQueryComponent(ids.last)}',
    };
    await context.push(route);
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${tr('live_title')} · ${_title(widget.version.desk)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (widget.role != 'viewer')
            FilledButton.icon(
              onPressed: () => open(),
              icon: const Icon(Icons.edit_outlined),
              label: Text(switch (widget.version.desk) {
                Desk.stock => tr('ledger_purchases_title'),
                Desk.tables => tr('trade_tables'),
                Desk.fees => tr('fee_title_plans'),
                Desk.rooms => tr('prop_title_rooms'),
              }),
            ),
          FutureBuilder<List<SourceRow>>(
            future: rows,
            builder: (ctx, s) {
              if (s.hasError) return Text(tr('trade_load'));
              if (!s.hasData) return const LinearProgressIndicator();
              if (s.requireData.isEmpty) return Text(tr('farm_nothing_saved'));
              return Column(
                children: [
                  TextField(
                    decoration: InputDecoration(
                      labelText: tr('prop_map_search'),
                    ),
                    onChanged: (s) =>
                        setState(() => query = s.toLowerCase().trim()),
                  ),
                  for (final row in s.requireData.where(
                    (r) => r.label.toLowerCase().contains(query),
                  ))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(row.label),
                      subtitle: Text(_rowInfo(widget.version.desk, row)),
                      onTap: widget.role == 'viewer' ? null : () => open(row),
                      trailing: widget.role == 'viewer'
                          ? null
                          : const Icon(Icons.chevron_right),
                    ),
                ],
              );
            },
          ),
          TextButton(
            onPressed: TeamSession.instance.leave,
            child: Text(tr('live_leave')),
          ),
        ],
      ),
    ),
  );
}
