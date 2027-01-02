part of 'dining_screen.dart';

String _newCode() {
  final random = math.Random.secure();
  return 'monova:table:v1:${List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
}

const _profileKey = 'monova.dining.profile';

extension _Pos on _DiningScreenState {
  Future<Map<String, dynamic>> _loadProfile(bool live) async {
    if (live) {
      try {
        return (await TeamSession.instance.module!.store.org
                    .collection('settings')
                    .doc('restaurant')
                    .get())
                .data() ??
            {};
      } catch (_) {
        return {'error': true};
      }
    }
    return (await LocalStore.open())
            .readList(_profileKey, strict: true)
            .firstOrNull ??
        {};
  }

  Future<void> _profile() async {
    final team = isLive(context) ? TeamSession.instance.module : null;
    if (shop['error'] == true) {
      _warn();
      await _load();
      return;
    }
    final fields = await showFeeForm(
      context,
      title: 'UPI · GSTIN',
      fields: [
        FeeField('name', tr('staff_name'), initial: shop['name'] ?? ''),
        FeeField(
          'series',
          '${tr('ledger_act_kind_bill')} # (A–Z, 0–9 · 1–3)',
          initial: shop['series'] ?? 'M',
        ),
        FeeField(
          'address',
          tr('biz_address'),
          initial: shop['address'] ?? '',
          optional: true,
        ),
        FeeField('upi', 'UPI ID', optional: true, initial: shop['upi'] ?? ''),
        FeeField(
          'gstin',
          'GSTIN',
          optional: true,
          initial: shop['gstin'] ?? '',
        ),
      ],
    );
    if (fields == null || !mounted) return;
    final gst = fields['gstin']!.toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{1,3}$').hasMatch(fields['series']!.toUpperCase()) ||
        (fields['upi']!.isNotEmpty && !validPayee(fields['upi']!)) ||
        (gst.isNotEmpty &&
            !RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][A-Z0-9]Z[A-Z0-9]$')
                .hasMatch(gst))) {
      _warn();
      return;
    }
    final row = {
      ...fields,
      'gstin': gst,
      'series': fields['series']!.toUpperCase(),
    };
    try {
      if (team == null) {
        await (await LocalStore.open()).writeList(_profileKey, [row]);
      } else {
        await team.store.org.collection('settings').doc('restaurant').set(row);
      }
      if (mounted) await _load();
    } catch (_) {
      if (mounted) _warn();
    }
  }

  void _warn() =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('trade_check'))));
  Future<void> _tableQr(String id) async {
    if (settings[id]?['code'] == null) {
      await _save(
        () async => (await LocalStore.open()).writeList(_tableKey, [
          for (final row in settings.values)
            if (row['id'] == id) {...row, 'code': _newCode()} else row,
        ]),
      );
    }
    if (!mounted) return;
    final String? code = settings[id]?['code'];
    if (code == null) return;
    final title = "${tr('trade_table')} ${tableLabel(id)}";
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: SizedBox(
          width: 230,
          child: QrImageView(data: code, backgroundColor: Colors.white),
        ),
        actions: [_printButton(ctx, title, code)],
      ),
    );
  }

  Future<void> _scanTable() async {
    bool done = false;
    final id = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: Text("QR · ${tr('trade_table')}")),
          body: MobileScanner(
            onDetect: (capture) {
              if (done || !ctx.mounted) return;
              final matches = {
                for (final item in capture.barcodes)
                  for (final r in settings.values)
                    if (item.rawValue != null && item.rawValue == r['code'])
                      r['id'] as String,
              };
              done = true;
              Navigator.pop(ctx, matches.length == 1 ? matches.single : '');
            },
          ),
        ),
      ),
    );
    if (id == null || !mounted) return;
    if (id.isEmpty) {
      _warn();
      return;
    }
    await _order(
      id,
      all.where((t) => t.table == id && (t.open || t.pending)).firstOrNull,
    );
  }
}

Future<String?> _paymentDialog(
  BuildContext context,
  Ticket bill,
  Map<String, dynamic> shop,
  Set<String> refs,
) {
  String ref = '';
  final String upi = shop['upi'] ?? '';
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => AlertDialog(
        scrollable: true,
        title: Text('UPI · ${_money(bill.amounts.received)}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (validPayee(upi) && bill.business.trim().isNotEmpty) ...[
              Text(bill.business),
              SelectableText(upi),
              SizedBox(
                width: 230,
                child: QrImageView(
                  data: paymentCode(upi, bill.business, bill),
                  backgroundColor: Colors.white,
                ),
              ),
            ],
            Text(tr('biz_bank')),
            const SizedBox(height: 16),
            TextField(
              decoration: InputDecoration(
                labelText: 'UPI RRN · 12',
                errorText: ref.isNotEmpty && refs.contains(ref)
                    ? tr('bridge_duplicate')
                    : null,
              ),
              keyboardType: TextInputType.number,
              maxLength: 12,
              onChanged: (v) => update(() => ref = v.trim()),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('common_cancel')),
          ),
          FilledButton(
            onPressed: validTransfer(ref) && !refs.contains(ref)
                ? () => Navigator.pop(ctx, ref)
                : null,
            child: Text(tr('ledger_sip_mark_paid')),
          ),
        ],
      ),
    ),
  );
}

Widget _printButton(BuildContext context, String text, [String? code]) =>
    OutlinedButton.icon(
      icon: const Icon(Icons.print_outlined),
      label: Text(tr('rep_print')),
      onPressed: () async {
        try {
          final dir = Directionality.of(context);
          await Printing.layoutPdf(
            onLayout: (format) async {
              final pdf = pw.Document();
              final width = math.min(320.0, format.availableWidth - 12);
              final rows = <pw.Widget>[];
              for (final line in text.split('\n')) {
                final p = TextPainter(
                  text: TextSpan(
                    text: line.isEmpty ? ' ' : line,
                    style: const TextStyle(fontSize: 30, color: Colors.black),
                  ),
                  textDirection: dir,
                )..layout(maxWidth: width * 3);
                final recorder = ui.PictureRecorder();
                p.paint(Canvas(recorder), Offset.zero);
                final pic = recorder.endRecording();
                final image = await pic.toImage(
                  (width * 3).ceil(),
                  p.height.ceil(),
                );
                final png = (await image.toByteData(
                  format: ui.ImageByteFormat.png,
                ))!;
                rows.add(
                  pw.Image(
                    pw.MemoryImage(png.buffer.asUint8List()),
                    width: width,
                  ),
                );
                image.dispose();
                pic.dispose();
                p.dispose();
              }
              if (code != null) {
                final size = math.min(150.0, width);
                rows.add(
                  pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: code,
                    width: size,
                    height: size,
                  ),
                );
              }
              pdf.addPage(
                pw.MultiPage(
                  pageFormat: format,
                  margin: pw.EdgeInsets.fromLTRB(
                    format.marginLeft + 6,
                    format.marginTop + 6,
                    format.marginRight + 6,
                    format.marginBottom + 6,
                  ),
                  build: (_) => rows,
                ),
              );
              return pdf.save();
            },
          );
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(tr('trade_retry'))));
          }
        }
      },
    );

Future<Map<String, dynamic>?> _providerDialog(
  BuildContext context,
  DocumentReference<Map<String, dynamic>> ref,
  Ticket ticket,
) {
  final events = ref
      .snapshots(includeMetadataChanges: true)
      .where((s) => !s.metadata.hasPendingWrites && !s.metadata.isFromCache);
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (ctx) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: events,
      builder: (_, s) {
        final data = s.data?.data();
        final valid = !s.hasError && data?['amount'] == ticket.amounts.received;
        final paid = valid && capturedForBill(data, ticket.amounts.received);
        Widget qrImage(Object? encoded) {
          if (encoded is String && encoded.isNotEmpty) {
            try {
              return Image.memory(
                base64Decode(encoded),
                width: 240,
                errorBuilder: (_, _, _) => Text(tr('bridge_retry')),
              );
            } on FormatException {
              return Text(tr('bridge_retry'));
            }
          }
          return Text(tr('bridge_retry'));
        }

        return AlertDialog(
          scrollable: true,
          title: Text('Razorpay · ${_money(ticket.amounts.received)}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (valid &&
                  data?['state'] == 'waiting' &&
                  data?['image'] != null)
                qrImage(data!['image']),
              if (paid)
                Text("${tr('fee_paid')} · ${data?['payment']}")
              else if (s.hasError ||
                  s.hasData &&
                      (!valid ||
                          data?['state'] == 'review' ||
                          data?['state'] == 'captured'))
                Text(tr('bridge_retry'))
              else
                Text(tr('biz_pending')),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr('common_cancel')),
            ),
            FilledButton(
              onPressed: paid ? () => Navigator.pop(ctx, data) : null,
              child: Text(tr('common_save')),
            ),
          ],
        );
      },
    ),
  );
}
