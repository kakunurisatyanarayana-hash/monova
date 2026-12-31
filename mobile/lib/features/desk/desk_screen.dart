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
  late Desk section = widget.initial;
  String? owner;
  String role = 'owner';
  String search = '';
  bool saving = false;
  late DeskStore store = DeskStore(section);
  late Stream<DeskBook> stream = store.watch();
  late DateTime date = DateTime.now();
  StreamSubscription<User?>? auth;
  @override
  void dispose() {
    auth?.cancel();
    super.dispose();
  }

  void switchTo(Desk d, {String? team, String access = 'owner'}) {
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
      search = '';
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
        message('Sign in with a verified account to share records.');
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
            ? 'This record changed. Review the latest balance and try again.'
            : 'Could not save. Check access and connection, then refresh.',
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
              tooltip: 'Return to this device',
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
                            child: Text(
                              shared
                                  ? 'Shared · $role · ${owner!.substring(0, min(8, owner!.length))}'
                                  : tr('desk_local'),
                              style: Theme.of(context).textTheme.bodySmall,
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
                    key: ObjectKey(stream),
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
                              if (shared)
                                const Text('Waiting for a secure connection'),
                            ],
                          ),
                        );
                      }
                      return content(s.requireData);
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
      children: [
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
                      icon: const Icon(Icons.calendar_today_outlined, size: 17),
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
                      Text(
                        '${p.name.toUpperCase()}  ${_price(b.total(date, p))}',
                      ),
                  ],
                ),
                if (counts.isNotEmpty)
                  Text(
                    'Last cash count ${_price(counts.first.amount)} · Difference ${_price(counts.first.amount - cash)}',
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
        if (owner == null) _OriginalSummary(section, date),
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
              key: ValueKey(section),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                labelText: tr('prop_map_search'),
              ),
              onChanged: (v) => setState(() => search = v.trim().toLowerCase()),
            ),
          ],
          if (b.heads.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(tr('desk_hint_${section.name}')),
            ),
          for (final e in list)
            Card(
              child: ExpansionTile(
                title: Text(e.label),
                subtitle: Text(switch (section) {
                  Desk.stock =>
                    '${tr('desk_stock')} · ${e.balance}  ·  Sold ${e.paid}',
                  Desk.fees =>
                    'Due ${_price(e.balance)} · Paid ${_price(e.paid)}',
                  Desk.tables => '${e.state} · ${_price(e.balance)}',
                  Desk.rooms => '${e.state} ${e.state == 'free' ? '' : e.note}',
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
    );
  }

  Widget history(DeskEvent e) {
    final time = TimeOfDay.fromDateTime(e.time).format(context);
    final receipt =
        '${_verb(e.task)} · ${e.label}\n${dayLabel(e.time)} $time\n#${e.id}\n${e.note}\n${e.units > 0 ? '${tr('trade_qty')} ${e.units} · ' : ''}${e.pay == Pay.none ? '' : e.pay.name.toUpperCase()} ${_price(e.amount)}';
    return ListTile(
      title: Text('${_verb(e.task)} · ${e.label}'),
      subtitle: Text(
        '$time · #${e.id.substring(0, 10)} · ${e.actor}\n${e.note.isEmpty ? '' : '${e.note} · '}${e.units > 0 ? '${tr('trade_qty')} ${e.units} · ' : ''}${e.pay == Pay.none ? '' : e.pay.name.toUpperCase()} ${_price(e.amount)}',
      ),
      trailing: IconButton(
        tooltip: 'Copy receipt',
        icon: const Icon(Icons.copy_outlined),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: receipt));
          message('Copied');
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
    if (task == Task.count) name.text = 'Cash · ${widget.id}';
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
        setState(() => error = 'Already listed. Select the existing record.');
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
          'note' => 'Add a reference or reason.',
          _ => 'Check the name, amount and quantity.',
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
                  decoration: const InputDecoration(
                    labelText: 'Use a saved name or item',
                  ),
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
                  Desk.stock => 'Product or SKU',
                  Desk.fees => 'Class · section · roll number',
                  Desk.tables => 'Table or takeaway number',
                  Desk.rooms => 'Property · room or bed',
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
                    ? 'Cash in drawer (exclude opening float)'
                    : 'Total amount',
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
                  label: Text(p.name.toUpperCase()),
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
              Task.order => 'Items and quantities',
              Task.reserve || Task.arrive => 'Booking code and dates',
              Task.refund || Task.cancel => 'Reason and receipt reference',
              Task.receive ||
              Task.vendorReturn => 'Vendor or invoice reference',
              _ => 'Note or reference (optional)',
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
  const _OriginalSummary(this.desk, this.date);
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
        return '${tr('fee_payments')} ${_price(received)} · ${tr('actv_refunds')} ${_price(refunds)} · Net ${_price(received - refunds)}';
      case Desk.tables:
        final d = DiningDay(await DiningStore.load(), date);
        return 'Cash ${_price(d.amount(Tender.cash) + d.tipsFor(Tender.cash))} · UPI ${_price(d.amount(Tender.upi) + d.tipsFor(Tender.upi))} · Card ${_price(d.amount(Tender.card) + d.tipsFor(Tender.card))} · Credit ${_price(d.amount(Tender.credit))}';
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
      subtitle: const Text('Existing records · separate from this register'),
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
      setState(() => error = 'Enter another account’s ID.');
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
          'at': FieldValue.serverTimestamp(),
        });
        if (mounted) {
          setState(() => error = 'Access updated · $role');
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Check the ID, access and network connection.');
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
      const Text(
        'A shared register uses Firebase. Only new records entered there are shared. Use codes instead of personal details. Your existing local records stay on this device.',
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('My account ID'),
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
        child: const Text('Open my shared register'),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: input,
        enabled: !working,
        decoration: const InputDecoration(
          labelText: 'Owner or employee account ID',
        ),
      ),
      OutlinedButton(
        onPressed: working ? null : () => apply(true),
        child: const Text('Join this owner’s register'),
      ),
      const Divider(),
      const Text('Manage my employees · one section per employee'),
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
              label: Text(r),
              selected: role == r,
              onSelected: working ? null : (_) => setState(() => role = r),
            ),
        ],
      ),
      OutlinedButton(
        onPressed: working ? null : () => apply(false),
        child: const Text('Update employee access'),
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
                    '${_title(Desk.values.byName(member.get("section")))} · ${member.get("role")}',
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: working
                      ? null
                      : () => setState(() {
                          input.text = member.id;
                          role = member.get('role');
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
