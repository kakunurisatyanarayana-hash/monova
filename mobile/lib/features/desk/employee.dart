part of 'staff_screen.dart';

Future<void> _action(BuildContext context, Future<void> Function() run) async {
  try {
    await run();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              e is StateError &&
                      ['date', 'duplicate', 'paid'].contains(e.message)
                  ? 'biz_month'
                  : 'bridge_retry',
            ),
          ),
        ),
      );
    }
  }
}

class _LinkEmployee extends StatelessWidget {
  const _LinkEmployee({required this.book, required this.row});
  final PayrollBook book;
  final RowData row;
  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<DocumentSnapshot<RowData>>(
    stream: book.employees
        .doc(row['id'])
        .snapshots(includeMetadataChanges: true),
    builder: (context, s) {
      if (s.hasError) return Text(tr('bridge_retry'));
      if (!s.hasData || s.data!.metadata.isFromCache) {
        return const SizedBox.shrink();
      }
      final uid = s.data!.data()?['uid'];
      return Column(
        children: [
          if (uid != null) SelectableText('${tr('pay_self')} \u00b7 $uid'),
          TextButton.icon(
            icon: Icon(uid == null ? Icons.link : Icons.link_off),
            label: Text(tr(uid == null ? 'pay_link' : 'bridge_unlink')),
            onPressed: () async {
              final m = await showFeeForm(
                context,
                title:
                    "${row['name']} \u00b7 ${tr(uid == null ? 'pay_link' : 'bridge_unlink')}",
                fields: [
                  if (uid == null) FeeField('uid', 'Firebase UID'),
                  FeeField('code', tr('staff_code')),
                ],
              );
              if (!context.mounted || m == null) return;
              await _action(context, () async {
                if (m['code'] != row['code']) throw StateError('code');
                await book.link(row, m['uid'], expected: uid);
              });
            },
          ),
        ],
      );
    },
  );
}

class _Inbox extends StatelessWidget {
  const _Inbox({required this.book, required this.rows});
  final PayrollBook book;
  final List<RowData> rows;
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<RowData>>(
    stream: book.employees.snapshots(includeMetadataChanges: true),
    builder: (context, s) {
      if (s.hasError) return Text(tr('bridge_retry'));
      if (!s.hasData || s.data!.metadata.isFromCache) {
        return const SizedBox.shrink();
      }
      final data = {for (final r in rows) r['id']: r};
      return Column(
        children: [
          for (final d in s.data!.docs)
            if (d.data()['application'] != null && data[d.id] != null)
              _entry(context, d.data(), data[d.id]!),
        ],
      );
    },
  );
  Widget _entry(BuildContext context, RowData employee, RowData row) {
    final a = employee['application'];
    final from = DateTime.tryParse(a['from']);
    final to = DateTime.tryParse(a['to']);
    RowData? approved;
    if (from != null &&
        to != null &&
        leaveDay(from) == a['from'] &&
        leaveDay(to) == a['to'] &&
        (row['start'] == null || row['start'].compareTo(monthKey(from)) <= 0)) {
      final p = PayMonth(row, from);
      try {
        final requested = p.request(
          from,
          to,
          a['paid'],
          a['reason'],
          employee['uid'],
        );
        approved = PayMonth(
          requested,
          from,
        ).decide(p.requests.length, true, book.uid);
      } on StateError {
        approved = null;
      }
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text(
              "${row['name']} \u00b7 ${row['code']} \u00b7 ${tr('biz_pending')}",
            ),
            _application(a),
            if (approved == null) Text(tr('bridge_check')),
            Wrap(
              children: [
                for (final yes in [true, false])
                  TextButton(
                    onPressed: yes && approved == null
                        ? null
                        : () => _action(
                            context,
                            () => book.save(
                              yes ? approved! : row,
                              decision: employee,
                              approved: yes,
                            ),
                          ),
                    child: Text(tr(yes ? 'biz_approve' : 'biz_reject')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Widget _application(RowData a) => Text(
  "${a['from']} \u2013 ${a['to']} \u00b7 ${tr(a['paid'] ? 'staff_paid' : 'staff_unpaid')}\n${a['reason']}",
);

Future<void> _openEmployee(BuildContext context, String uid) async {
  final m = await showFeeForm(
    context,
    title: tr('pay_self'),
    fields: [
      FeeField('owner', "${tr('bridge_owner')} \u00b7 Firebase UID"),
      FeeField('code', tr('staff_code')),
    ],
  );
  if (!context.mounted ||
      m == null ||
      FirebaseAuth.instance.currentUser?.uid != uid) {
    return;
  }
  final owner = m['owner']!;
  if (owner.contains('/') || owner.length > 128 || m['code']!.length > 256) {
    return;
  }
  final ref = PayrollBook(owner).employees.doc(PayrollBook.staffId(m['code']!));
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: MonovaPageTitle(tr('pay_self'))),
        body: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (_, auth) => auth.data?.uid != uid
              ? Text(tr('bridge_retry'))
              : StreamBuilder<DocumentSnapshot<RowData>>(
                  stream: ref.snapshots(includeMetadataChanges: true),
                  builder: (ctx, s) {
                    if (s.hasError) return Text(tr('bridge_retry'));
                    if (!s.hasData || s.data!.metadata.isFromCache) {
                      return const LoadingBox();
                    }
                    final data = s.data!.data();
                    if (data == null || data['uid'] != uid) {
                      return Text(tr('bridge_retry'));
                    }
                    final slips = Map<String, dynamic>.from(data['slips']);
                    final months = slips.keys.toList()
                      ..sort((a, b) => b.compareTo(a));
                    final app = data['application'];
                    final last = data['last'];
                    return ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Text(
                          "${data['name']} \u00b7 ${data['code']}",
                          style: Theme.of(ctx).textTheme.titleLarge,
                        ),
                        if (app != null) ...[
                          Text(tr('biz_pending')),
                          _application(app),
                          TextButton(
                            onPressed: () => _action(
                              ctx,
                              () => _submit(ref, uid, app, null),
                            ),
                            child: Text(tr('common_cancel')),
                          ),
                        ] else
                          FilledButton(
                            onPressed: () => _apply(ctx, ref, uid, months),
                            child: Text(tr('biz_request')),
                          ),
                        if (last != null) ...[
                          Text(tr('biz_${last['status']}')),
                          _application(last),
                        ],
                        const Divider(),
                        if (months.isEmpty) Text(tr('bridge_current')),
                        for (final month in months) _slip(slips[month]),
                      ],
                    );
                  },
                ),
        ),
      ),
    ),
  );
}

Widget _slip(RowData p) => Card(
  child: ExpansionTile(
    title: Text("${p['month']} \u00b7 ${tr('fee_paid')} ${_rupees(p['paid'])}"),
    childrenPadding: const EdgeInsets.all(12),
    children: [
      for (final line in <String, dynamic>{
        tr('staff_base'): p['base'],
        tr('staff_extra'): p['bonus'],
        tr('staff_unpaid'): p['unpaid'],
        tr('staff_cut'): p['cut'],
        ...p['lines'],
        tr('staff_net'): p['net'],
      }.entries)
        Text("${line.key}   ${_rupees(line.value)}"),
      Text(dayLabel(DateTime.parse(p['paidAt']))),
    ],
  ),
);

Future<void> _submit(
  DocumentReference<RowData> ref,
  String uid,
  RowData? old,
  RowData? next,
) async {
  final ok = await FirebaseFirestore.instance.runTransaction<bool>((tx) async {
    final data = (await tx.get(ref)).data();
    if (data == null ||
        data['uid'] != uid ||
        FirebaseAuth.instance.currentUser?.uid != uid ||
        data['application']?['at'] != old?['at'] ||
        next != null &&
            data['slips'].containsKey(next['from'].substring(0, 7))) {
      return false;
    }
    tx.update(ref, {'application': next});
    return true;
  });
  if (!ok) throw StateError('stale');
}

Future<void> _apply(
  BuildContext context,
  DocumentReference<RowData> ref,
  String uid,
  List<String> months,
) async {
  final m = await showFeeForm(
    context,
    title: tr('biz_request'),
    fields: [
      FeeField('from', tr('biz_from'), date: true),
      FeeField('to', tr('biz_to'), date: true),
      FeeField(
        'kind',
        tr('staff_leave'),
        choices: {'paid': tr('staff_paid'), 'unpaid': tr('staff_unpaid')},
      ),
      FeeField('reason', tr('fee_reason')),
    ],
  );
  if (m == null || !context.mounted) return;
  await _action(context, () async {
    if (m['from']!.compareTo(m['to']!) > 0 ||
        m['from']!.substring(0, 7) != m['to']!.substring(0, 7) ||
        months.contains(m['from']!.substring(0, 7)) ||
        m['reason']!.length > 500) {
      throw StateError('date');
    }
    await _submit(ref, uid, null, {
      'from': m['from'],
      'to': m['to'],
      'reason': m['reason'],
      'paid': m['kind'] == 'paid',
      'at': FieldValue.serverTimestamp(),
    });
  });
}
