import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';

import '../../core/cloud.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/business/staff.dart';
import '../../core/business/operations.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../fees/fee_forms.dart';

part 'payroll_team.dart';
part 'employee.dart';

String _rupees(int n) => money(n / 100);
String _field(int n) => n == 0 ? '' : (n / 100).toStringAsFixed(2);

class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key, this.book});
  final PayrollBook? book;
  @override
  State<StaffScreen> createState() => _StaffState();
}

class _StaffState extends State<StaffScreen> {
  DateTime date = DateTime.now();
  Stream<List<RowData>> load() =>
      widget.book?.watch() ?? StaffStore.load().asStream();
  late Stream<List<RowData>> records = load();
  String get actor => widget.book?.uid ?? 'local';
  String query = '';
  void reload() => setState(() {
    records = load();
  });
  void message(String key) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr(key))));
    }
  }

  Future<void> save(RowData row) async {
    try {
      if (widget.book == null) {
        await StaffStore.save(row);
      } else {
        await widget.book!.save(row);
      }
    } catch (e) {
      message(
        e is StateError && e.message == 'duplicate'
            ? 'bridge_duplicate'
            : e is StateError && e.message == 'pending'
            ? 'biz_pending'
            : 'bridge_retry',
      );
    }
    if (mounted) reload();
  }

  Future<void> profile([RowData? row]) async {
    final m = await showFeeForm(
      context,
      title: row == null ? tr('staff_add') : tr('voice_edit'),
      fields: [
        FeeField('name', tr('staff_name'), initial: row?['name'] ?? ''),
        if (row == null || widget.book == null)
          FeeField('code', tr('staff_code'), initial: row?['code'] ?? ''),
        FeeField('job', tr('prop_person_role'), initial: row?['job'] ?? ''),
        FeeField(
          'dept',
          tr('staff_dept'),
          initial: row?['dept'] ?? '',
          optional: true,
        ),
        FeeField(
          'base',
          tr('staff_base'),
          initial: _field(row?['base'] ?? 0),
          number: true,
        ),
        FeeField(
          'rate',
          tr('staff_rate'),
          initial: _field(row?['rate'] ?? 0),
          number: true,
          optional: true,
        ),
      ],
    );
    if (m == null || !mounted) return;
    await save({
      ...?row,
      ...m,
      'start': row?['start'] ?? monthKey(date),
      'base': rupeesToPaise(m['base']!)!,
      'rate': rupeesToPaise(m['rate']!) ?? 0,
    });
  }

  Future<void> deductions(PayMonth pay) async {
    final rules = pay.policy;
    final wages = pay.data['wages'] ?? {};
    final fields = await showFeeForm(
      context,
      title: "${tr('pay_law')} · ${pay.key}",
      fields: [
        FeeField(
          'pf',
          "EPF · ${tr('pay_from')}",
          initial: rules['pf'] ?? 'off',
          choices: {
            'off': '—',
            '12': '12% · ≤ ₹15,000',
            '10': '10% · ≤ ₹15,000',
            '12full': '12% · ${tr('pay_full')}',
            '10full': '10% · ${tr('pay_full')}',
          },
        ),
        FeeField(
          'esi',
          "ESI · ${tr('pay_from')}",
          initial: rules['esi'] ?? 'off',
          choices: {
            'off': '—',
            'yes': '0.75%',
            'exempt': '0% · ≤ ₹176 / ${tr('pay_day')}',
          },
        ),
        FeeField(
          'pt',
          "PT · ${tr('pay_from')}",
          initial: rules['pt'] ?? 'off',
          choices: {'off': '—', 'tg': 'Telangana'},
        ),
        for (final k in ['pf', 'esi', 'pt', 'manual', 'tds'])
          FeeField(
            'w_$k',
            "${k == 'pf'
                ? 'EPF'
                : k == 'manual'
                ? 'PT'
                : k.toUpperCase()} · ${k == 'tds' || k == 'manual' ? tr('pay_fixed') : tr('pay_basis')}",
            initial: _field(wages[k] ?? 0),
            number: true,
            optional: true,
          ),
      ],
    );
    if (fields == null || !mounted) return;
    if (fields['pt'] == 'tg' && fields['w_manual']!.isNotEmpty) {
      message('bridge_check');
      return;
    }
    final amounts = <String, dynamic>{
      for (final k in ['pf', 'esi', 'pt', 'manual', 'tds'])
        if (fields['w_$k']!.isNotEmpty) k: rupeesToPaise(fields['w_$k']!)!,
    };
    final updated = pay.configure({
      for (final k in ['pf', 'esi', 'pt']) k: fields[k],
    }, amounts);
    final preview = PayMonth(updated, pay.date);
    final yes = await FormSheet.show<bool>(
      context,
      title: tr('pay_law'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text("${pay.staff['name']} · ${pay.key}"),
          Text(tr('pay_review')),
          summary(preview),
          FilledButton(
            onPressed: () =>
                Navigator.of(context, rootNavigator: true).pop(true),
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(context, rootNavigator: true).pop(false),
            child: Text(tr('common_cancel')),
          ),
        ],
      ),
    );
    if (yes == true && mounted) await save(updated);
  }

  Future<void> adjust(PayMonth pay) async {
    final m = await showFeeForm(
      context,
      title: tr('staff_adjust'),
      fields: [
        FeeField(
          'base',
          tr('staff_base'),
          number: true,
          initial: _field(pay.base),
        ),
        FeeField(
          'rate',
          tr('staff_rate'),
          number: true,
          optional: true,
          initial: _field(pay.rate),
        ),
        FeeField(
          'bonus',
          tr('staff_extra'),
          number: true,
          optional: true,
          initial: _field(pay.bonus),
        ),
        FeeField(
          'cut',
          tr('staff_cut'),
          number: true,
          optional: true,
          initial: _field(pay.cut),
        ),
        FeeField(
          'note',
          tr('cvault_kind_note'),
          optional: true,
          initial: pay.data['note'] ?? '',
        ),
      ],
    );
    if (m == null || !mounted) return;
    await save(
      pay.change({
        for (final key in ['base', 'rate', 'bonus', 'cut'])
          key: rupeesToPaise(m[key]!) ?? 0,
        'note': m['note'],
      }),
    );
  }

  Future<void> correct(PayMonth pay) async {
    final fields = await showFeeForm(
      context,
      title: tr('staff_adjust'),
      fields: [
        FeeField(
          'paid',
          tr('fee_paid'),
          initial: _field(pay.recorded),
          number: true,
        ),
        FeeField('why', tr('fee_reason')),
      ],
    );
    if (fields == null || !mounted) return;
    final paid = rupeesToPaise(fields['paid']!)!;
    if (paid != pay.recorded) {
      await save(pay.correct(paid: paid, reason: fields['why']!));
    }
  }

  Future<void> request(PayMonth pay) async {
    final m = await showFeeForm(
      context,
      title: tr('biz_request'),
      fields: [
        FeeField(
          'from',
          tr('biz_from'),
          date: true,
          initial: leaveDay(pay.date),
        ),
        FeeField('to', tr('biz_to'), date: true, initial: leaveDay(pay.date)),
        FeeField(
          'kind',
          tr('staff_leave'),
          choices: {'paid': tr('staff_paid'), 'unpaid': tr('staff_unpaid')},
        ),
        FeeField('reason', tr('fee_reason')),
      ],
    );
    if (!mounted || m == null) {
      return;
    }
    try {
      await save(
        pay.request(
          DateTime.parse(m['from']!),
          DateTime.parse(m['to']!),
          m['kind'] == 'paid',
          m['reason']!,
          actor,
        ),
      );
    } on StateError catch (e) {
      message(e.message == 'date' ? 'biz_month' : 'bridge_duplicate');
    }
  }

  Future<void> leave(PayMonth pay) async {
    final first = DateTime(date.year, date.month);
    final day = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: first,
      lastDate: DateTime(date.year, date.month + 1, 0),
    );
    if (!mounted || day == null) return;
    if (pay.pending.any((r) => r['days'].contains(leaveDay(day)))) {
      message('bridge_duplicate');
      return;
    }
    final old = pay.leave[leaveDay(day)];
    final m = await showFeeForm(
      context,
      title: dayLabel(day),
      fields: [
        FeeField(
          'kind',
          tr('staff_leave'),
          initial: old == null
              ? ''
              : old['paid']
              ? 'paid'
              : 'unpaid',
          choices: {
            'paid': tr('staff_paid'),
            'unpaid': tr('staff_unpaid'),
            if (old != null) 'remove': tr('ledger_remove'),
          },
        ),
        FeeField(
          'reason',
          tr('fee_reason'),
          initial: old?['note'] ?? '',
          optional: true,
        ),
      ],
    );
    if (m == null || !mounted) return;
    await save(
      pay.setLeave(
        day,
        paid: m['kind'] == 'remove' ? null : m['kind'] == 'paid',
        note: m['reason'] ?? '',
      ),
    );
  }

  Future<void> settle(PayMonth pay) async {
    if (pay.net < 0) {
      message('bridge_check');
      return;
    }
    final yes = await FormSheet.show<bool>(
      context,
      title: tr('ledger_sip_mark_paid'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text("${pay.staff['name']} / ${pay.key}"),
          summary(pay),
          Text(tr('staff_final')),
          FilledButton(
            onPressed: () =>
                Navigator.of(context, rootNavigator: true).pop(true),
            child: Text(tr('ledger_sip_mark_paid')),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(context, rootNavigator: true).pop(false),
            child: Text(tr('common_cancel')),
          ),
        ],
      ),
    );
    if (yes == true && mounted) await save(pay.change({}, settle: true));
  }

  Widget summary(PayMonth p) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        "${tr('staff_base')} ${_rupees(p.base)} + ${tr('staff_extra')} ${_rupees(p.bonus)}",
      ),
      Text(
        "${tr('staff_unpaid')} ${p.unpaid} x ${_rupees(p.rate)} / ${tr('staff_cut')} ${_rupees(p.cut)}",
      ),
      for (final line in p.lines.entries)
        Text('${line.key}   ${_rupees(line.value)}'),
      if (!p.closed && p.lines.isNotEmpty)
        Text(
          [
            for (final k in ['EPF', 'ESI', 'PT'])
              if (p.lines.containsKey(k) &&
                  (k != 'PT' || p.policy['pt'] == 'tg'))
                '$k · ${_rupees(p.wage(k == 'EPF' ? 'pf' : k.toLowerCase(), k == 'EPF' ? p.earned : p.gross))}',
          ].join(' / '),
        ),
      if ((p.data['note'] ?? '').isNotEmpty) Text(p.data['note']),
      Text(
        "${tr('staff_net')} ${_rupees(p.net)}",
        style: Theme.of(context).textTheme.titleMedium,
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: MonovaPageTitle(tr('staff_title')),
      actions: [
        if (widget.book == null)
          IconButton(
            tooltip: tr('desk_team'),
            icon: const Icon(Icons.groups_outlined),
            onPressed: () => _payrollAccess(context),
          ),
      ],
    ),
    body: StreamBuilder<List<RowData>>(
      stream: records,
      builder: (ctx, s) {
        if (s.hasError) return ErrorState(error: s.error!, onRetry: reload);
        if (!s.hasData) return const LoadingBox();
        final all = s.requireData
            .where(
              (r) =>
                  r['start'] == null ||
                  r['start'].compareTo(monthKey(date)) <= 0,
            )
            .map((r) => PayMonth(r, date))
            .toList();
        int amount(bool paid) => all
            .where((p) => p.closed == paid)
            .fold<int>(0, (a, p) => a + p.recorded);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(tr(widget.book == null ? 'desk_local' : 'bridge_shared')),
            if (widget.book != null) ...[
              SelectableText(widget.book!.owner),
              _Inbox(book: widget.book!, rows: s.requireData),
            ],
            Row(
              children: [
                IconButton(
                  onPressed: () => setState(
                    () => date = DateTime(date.year, date.month - 1),
                  ),
                  tooltip: MaterialLocalizations.of(context)
                      .previousMonthTooltip,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    MaterialLocalizations.of(context).formatMonthYear(date),
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  onPressed: () => setState(
                    () => date = DateTime(date.year, date.month + 1),
                  ),
                  tooltip: MaterialLocalizations.of(context).nextMonthTooltip,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Text(
              "${tr('fee_paid')} ${_rupees(amount(true))} / ${tr('fin_loans_due')} ${_rupees(amount(false))}",
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => profile(),
              icon: const Icon(Icons.person_add_alt_1),
              label: Text(tr('staff_add')),
            ),
            if (all.isNotEmpty) ...[
              const SizedBox(height: 16),
              TextField(
                decoration: InputDecoration(labelText: tr('prop_map_search')),
                onChanged: (s) =>
                    setState(() => query = s.toLowerCase().trim()),
              ),
              const SizedBox(height: 12),
            ],
            for (final p in all.where(
              (p) => [
                'name',
                'code',
                'dept',
                'job',
              ].any((k) => p.staff[k].toString().toLowerCase().contains(query)),
            ))
              Card(
                child: ExpansionTile(
                  title: Text("${p.staff['name']} / ${p.staff['code']}"),
                  subtitle: Text(
                    "${p.staff['job']} ${p.staff['dept']}\n${tr(p.closed ? 'fee_paid' : 'fin_loans_due')} ${_rupees(p.recorded)}",
                  ),
                  childrenPadding: const EdgeInsets.all(12),
                  children: [
                    summary(p),
                    if (widget.book?.owner == actor)
                      _LinkEmployee(book: widget.book!, row: p.staff),
                    for (final (i, r) in p.requests.indexed) ...[
                      const Divider(),
                      Text(
                        "${r['days'].first} – ${r['days'].last} · ${tr(r['paid'] ? 'staff_paid' : 'staff_unpaid')} · ${r['reason']}",
                      ),
                      Text(tr('biz_${r['status']}')),
                      if (r['status'] == 'pending' &&
                          !p.closed &&
                          (widget.book == null || r['by'] != actor))
                        Wrap(
                          children: [
                            for (final yes in [true, false])
                              TextButton(
                                onPressed: () => save(p.decide(i, yes, actor)),
                                child: Text(
                                  tr(yes ? 'biz_approve' : 'biz_reject'),
                                ),
                              ),
                          ],
                        ),
                    ],
                    const SizedBox(height: 10),
                    for (final d in p.leave.keys.toList()..sort())
                      Text(
                        "$d / ${tr(p.leave[d]['paid'] ? 'staff_paid' : 'staff_unpaid')}${(p.leave[d]['note'] ?? '').isEmpty ? '' : " / ${p.leave[d]['note']}"}",
                      ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 8,
                      children: [
                        TextButton(
                          onPressed: () => profile(p.staff),
                          child: Text(tr('voice_edit')),
                        ),
                        if (!p.closed) ...[
                          OutlinedButton(
                            onPressed: () => deductions(p),
                            child: Text(tr('pay_law')),
                          ),
                          OutlinedButton(
                            onPressed: () => request(p),
                            child: Text(tr('biz_request')),
                          ),
                          if (widget.book == null)
                            OutlinedButton(
                              onPressed: () => leave(p),
                              child: Text(tr('staff_leave')),
                            ),
                          OutlinedButton(
                            onPressed: () => adjust(p),
                            child: Text(tr('staff_adjust')),
                          ),
                          FilledButton(
                            onPressed: p.net < 0 || p.pending.isNotEmpty
                                ? null
                                : () => settle(p),
                            child: Text(tr('ledger_sip_mark_paid')),
                          ),
                        ] else ...[
                          Text(dayLabel(DateTime.parse(p.data['paidAt']))),
                          TextButton(
                            onPressed: () => correct(p),
                            child: Text(tr('staff_adjust')),
                          ),
                          for (final c in p.corrections)
                            Text(
                              "${dayLabel(DateTime.parse(c['at']))} · ${_rupees(c['before'])} → ${_rupees(c['after'])} · ${c['reason']}",
                            ),
                          if (p.recorded != p.net)
                            Text(
                              "${tr('staff_base')} · ${_rupees(p.base)} / ${tr('staff_cut')} · ${_rupees(p.deduction)} / ${tr('fin_lc_total')} · ${_rupees(p.net)}",
                            ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    ),
  );
}
