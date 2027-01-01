part of 'staff_screen.dart';

class PayrollBook {
  PayrollBook(this.owner) : uid = FirebaseAuth.instance.currentUser!.uid;
  final String owner, uid;
  DocumentReference<RowData> get root =>
      FirebaseFirestore.instance.collection('payrollBooks').doc(owner);
  CollectionReference<RowData> get staff => root.collection('staff');
  void check() {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('account');
    }
  }

  Stream<List<RowData>> watch() => staff
      .snapshots(includeMetadataChanges: true)
      .where((s) => !s.metadata.isFromCache && !s.metadata.hasPendingWrites)
      .map((s) {
        check();
        return [
          for (final d in s.docs)
            {
              ...jsonDecode(d.get('body')) as RowData,
              'rev': d.get('rev'),
              'id': d.id,
            },
        ];
      });
  Future<void> save(RowData row) async {
    check();
    final code = row['code'].toString().trim().toLowerCase();
    final key = base64Url.encode(utf8.encode(code)).replaceAll('=', '');
    if (code.isEmpty ||
        key.length > 256 ||
        row['id'] != null && row['id'] != key) {
      throw StateError('duplicate');
    }
    final ref = staff.doc(key);
    final audit = ref.collection('history').doc();
    // Return expected conflicts across the web SDK boundary as plain values.
    final failure = await FirebaseFirestore.instance.runTransaction<String>((
      t,
    ) async {
      if (FirebaseAuth.instance.currentUser?.uid != uid) return 'account';
      final old = (await t.get(ref)).data();
      if (old?['op'] == audit.id) {
        return '';
      }
      if ((old?['rev'] ?? 0) != (row['rev'] ?? 0)) {
        return row['id'] == null ? 'duplicate' : 'stale';
      }
      final body = {...row}
        ..remove('id')
        ..remove('rev');
      final data = {
        'body': jsonEncode(body),
        'rev': (row['rev'] ?? 0) + 1,
        'actor': uid,
        'at': FieldValue.serverTimestamp(),
        'op': audit.id,
      };
      t.set(ref, data);
      t.set(audit, data);
      return '';
    });
    if (failure.isNotEmpty) throw StateError(failure);
  }
}

Future<void> _payrollAccess(BuildContext context) async {
  if (!cloudReady || FirebaseAuth.instance.currentUser?.emailVerified != true) {
    await context.push('/owner-account');
    if (!context.mounted ||
        !cloudReady ||
        FirebaseAuth.instance.currentUser?.emailVerified != true) {
      return;
    }
  }
  final uid = FirebaseAuth.instance.currentUser!.uid;
  final own = PayrollBook(uid);
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (ctx) {
        void open(String owner) {
          if (!ctx.mounted || FirebaseAuth.instance.currentUser?.uid != uid) {
            return;
          }
          Navigator.of(ctx).push(
            MaterialPageRoute<void>(
              builder: (_) => StreamBuilder<User?>(
                stream: FirebaseAuth.instance.authStateChanges(),
                builder: (_, s) => s.data?.uid == uid
                    ? StaffScreen(book: PayrollBook(owner))
                    : const SizedBox.shrink(),
              ),
            ),
          );
        }

        Future<void> choose(bool invite) async {
          final fields = await showFeeForm(
            ctx,
            title: tr(invite ? 'biz_manager' : 'bridge_shared'),
            fields: [
              FeeField('uid', 'Firebase UID'),
              if (invite)
                FeeField(
                  'role',
                  tr('prop_person_role'),
                  choices: {
                    'off': tr('bridge_revoked'),
                    'on': tr('biz_manager'),
                  },
                ),
            ],
          );
          if (fields == null || !ctx.mounted) {
            return;
          }
          final id = fields['uid']!;
          try {
            if (id.contains('/') || id == uid || id.length > 128) {
              throw ArgumentError();
            }
            if (!invite) {
              open(id);
              return;
            }
            own.check();
            await own.root.collection('managers').doc(id).set({
              'enabled': fields['role'] == 'on',
            });
          } catch (_) {
            if (ctx.mounted) {
              ScaffoldMessenger.of(ctx)
                  .showSnackBar(SnackBar(content: Text(tr('bridge_retry'))));
            }
          }
        }

        return Scaffold(
          appBar: AppBar(title: MonovaPageTitle(tr('staff_title'))),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SelectableText('Firebase UID · $uid'),
              FilledButton(
                onPressed: () => open(uid),
                child: Text(tr('bridge_shared')),
              ),
              OutlinedButton(
                onPressed: () => choose(false),
                child: Text(tr('biz_open')),
              ),
              const Divider(),
              Text(tr('biz_manager')),
              OutlinedButton(
                onPressed: () => choose(true),
                child: Text(tr('desk_team')),
              ),
              StreamBuilder<QuerySnapshot<RowData>>(
                stream: own.root
                    .collection('managers')
                    .snapshots(includeMetadataChanges: true),
                builder: (_, s) {
                  if (s.hasError) {
                    return Text(tr('bridge_retry'));
                  }
                  if (!s.hasData || s.data!.metadata.isFromCache) {
                    return const SizedBox.shrink();
                  }
                  return Column(
                    children: [
                      for (final d in s.data!.docs)
                        ListTile(
                          title: SelectableText(d.id),
                          subtitle: Text(
                            tr(
                              d.get('enabled')
                                  ? 'biz_manager'
                                  : 'bridge_revoked',
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    ),
  );
}
