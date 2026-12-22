import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:latlong2/latlong.dart';

import '../../core/format.dart';
import '../../core/qr_parts.dart';
import '../../core/qr_payloads.dart';
import '../../core/qr_store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../shared/date_inputs.dart';
import '../property/map_picker.dart';
import 'qr_common.dart';
import '../../core/i18n.dart';

/// Colour templates for the invitation card. Each is a background, text colour and accent.
class InviteTemplate {
  const InviteTemplate(this.name, this.background, this.ink, this.accent);

  final String name;
  final Color background;
  final Color ink;
  final Color accent;
}

const inviteTemplates = <InviteTemplate>[
  InviteTemplate('Cream', Color(0xFFFFF8F0), Color(0xFF3B2A1E), Color(0xFF8B5E3C)),
  InviteTemplate('Midnight', Color(0xFF1F2A44), Colors.white, Color(0xFFE7C873)),
  InviteTemplate('Lavender', Color(0xFFF3E9F7), Color(0xFF3A2250), Color(0xFF7B3FA0)),
];

String _id() => DateTime.now().microsecondsSinceEpoch.toString();

/// The wedding invitations on this phone, newest first.
class InvitationListScreen extends StatefulWidget {
  const InvitationListScreen({super.key});

  @override
  State<InvitationListScreen> createState() => _InvitationListScreenState();
}

class _InvitationListScreenState extends State<InvitationListScreen> {
  List<Invitation> _items = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await QrStore.loadInvitations();
    if (mounted) setState(() {
      _items = list;
      _loaded = true;
    });
  }

  Future<void> _new() async {
    final inv = await FormSheet.show<Invitation>(context, title: tr('grp_invite_new'), child: const InvitationForm());
    if (inv == null) return;
    final next = [inv, ..._items];
    setState(() => _items = next);
    await QrStore.saveInvitations(next);
    if (mounted) context.push('/qr/invites/${inv.id}');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('grp_qr_wedding_title'))),
      floatingActionButton: _loaded && _items.isNotEmpty
          ? FloatingActionButton.extended(onPressed: _new, icon: const Icon(Icons.add_rounded), label: Text(tr('grp_invite_new')))
          : null,
      body: !_loaded
          ? const LoadingBox()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                MonovaCard(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    tr('grp_invite_intro'),
                    style: TextStyle(color: c.muted, height: 1.4),
                  ),
                ),
                const SizedBox(height: 12),
                if (_items.isEmpty)
                  EmptyState(
                    icon: Icons.celebration_outlined,
                    title: tr('grp_invite_none_title'),
                    message: tr('grp_invite_none_msg'),
                    actionLabel: tr('grp_invite_create_first'),
                    onAction: _new,
                  )
                else
                  for (final inv in _items) ...[
                    MonovaCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () => context.push('/qr/invites/${inv.id}'),
                      child: Row(
                        children: [
                          Icon(Icons.favorite_border_rounded, color: c.accentStart),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${inv.bride} & ${inv.groom}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text('${dayLabel(inv.date)} · ${inv.venue}', style: TextStyle(color: c.muted, fontSize: 12)),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: c.muted),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
    );
  }
}

/// One invitation: a styled card with its QR code, template choice, sharing and PDF, and the guest list.
class InvitationDetailScreen extends StatefulWidget {
  const InvitationDetailScreen({super.key, required this.id});

  final String id;

  @override
  State<InvitationDetailScreen> createState() => _InvitationDetailScreenState();
}

class _InvitationDetailScreenState extends State<InvitationDetailScreen> {
  Invitation? _inv;
  bool _loaded = false;
  final _cardKey = GlobalKey();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await QrStore.loadInvitations();
    final matches = all.where((i) => i.id == widget.id).toList();
    if (mounted) setState(() {
      _inv = matches.isEmpty ? null : matches.first;
      _loaded = true;
    });
  }

  Future<void> _save(Invitation next) async {
    setState(() => _inv = next);
    final all = await QrStore.loadInvitations();
    await QrStore.saveInvitations([for (final i in all) i.id == next.id ? next : i]);
  }

  Future<void> _edit() async {
    final inv = _inv;
    if (inv == null) return;
    final updated = await FormSheet.show<Invitation>(context, title: tr('grp_invite_edit'), child: InvitationForm(initial: inv));
    if (updated == null) return;
    await _save(updated);
  }

  Future<void> _delete() async {
    final inv = _inv;
    if (inv == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('grp_invite_delete_q')),
        content: Text(tr('grp_invite_delete_msg')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('common_cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.monova.expense),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('common_delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final all = await QrStore.loadInvitations();
    await QrStore.saveInvitations([for (final i in all) if (i.id != inv.id) i]);
    final guests = await QrStore.loadGuests();
    await QrStore.saveGuests([for (final g in guests) if (g.eventId != inv.id) g]);
    if (mounted) context.pop();
  }

  Future<void> _sharePicture(Invitation inv) async {
    setState(() => _busy = true);
    try {
      final png = await captureQrPng(_cardKey);
      if (png == null) return;
      await shareQrPng(png, fileName: 'invitation-${inv.id}.png', text: trf('grp_invite_share_text', {'bride': inv.bride, 'groom': inv.groom}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _savePdf(Invitation inv) async {
    final bytes = await invitationPdf(inv);
    await Printing.sharePdf(bytes: bytes, filename: 'invitation-${inv.bride}-${inv.groom}.pdf'.replaceAll(' ', '_'));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final inv = _inv;
    if (!_loaded) return const Scaffold(body: LoadingBox());
    if (inv == null) {
      return Scaffold(
        appBar: AppBar(title: MonovaPageTitle(tr('grp_invite_title'))),
        body: EmptyState(icon: Icons.error_outline_rounded, title: tr('grp_invite_not_found'), message: tr('grp_may_be_deleted')),
      );
    }
    final template = inviteTemplates[inv.template.clamp(0, inviteTemplates.length - 1)];
    final problem = payloadProblem(invitationReadableText(inv));
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle('${inv.bride} & ${inv.groom}'),
        actions: [
          IconButton(tooltip: tr('grp_edit'), icon: const Icon(Icons.edit_outlined), onPressed: _edit),
          IconButton(tooltip: tr('common_delete'), icon: Icon(Icons.delete_outline_rounded, color: c.expense), onPressed: _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < inviteTemplates.length; i++)
                ChoiceChip(
                  label: Text(switch (inviteTemplates[i].name) {
                    'Cream' => tr('grp_invite_t_cream'),
                    'Midnight' => tr('grp_invite_t_midnight'),
                    'Lavender' => tr('grp_invite_t_lavender'),
                    final n => n,
                  }),
                  selected: inv.template == i,
                  onSelected: (_) => _save(inv.copyWith(template: i)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (problem != null)
            MonovaCard(
              padding: const EdgeInsets.all(14),
              child: Text(problem, style: TextStyle(color: c.expense, height: 1.4)),
            )
          else
            _InviteCard(invitation: inv, template: template, cardKey: _cardKey),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: problem != null || _busy ? null : () => _sharePicture(inv),
            icon: const Icon(Icons.share_rounded),
            label: Text(_busy ? tr('grp_invite_making_picture') : tr('grp_invite_share_picture')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: problem != null ? null : () => _savePdf(inv),
            icon: const Icon(Icons.picture_as_pdf_rounded),
            label: Text(tr('grp_invite_save_pdf')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => context.push('/qr/guests/${inv.id}'),
            icon: const Icon(Icons.groups_2_outlined),
            label: Text(tr('grp_invite_guest_list_btn')),
          ),
          const SizedBox(height: 12),
          Text(
            tr('grp_invite_bottom_note'),
            style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard({required this.invitation, required this.template, required this.cardKey});

  final Invitation invitation;
  final InviteTemplate template;
  final GlobalKey cardKey;

  @override
  Widget build(BuildContext context) {
    final inv = invitation;
    final ink = template.ink;
    return RepaintBoundary(
      key: cardKey,
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: template.background, borderRadius: BorderRadius.circular(20)),
        child: Column(
          children: [
            Text(tr('grp_invite_families'), textAlign: TextAlign.center, style: TextStyle(color: ink.withValues(alpha: 0.8), fontSize: 12)),
            const SizedBox(height: 8),
            Text(inv.bride, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 26, fontWeight: FontWeight.w800)),
            Text('&', style: TextStyle(color: template.accent, fontSize: 20, fontWeight: FontWeight.w700)),
            Text(inv.groom, textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            Text(dayLabel(inv.date), style: TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w700)),
            if (inv.timings.isNotEmpty) Text(inv.timings, style: TextStyle(color: ink.withValues(alpha: 0.85))),
            const SizedBox(height: 6),
            Text(inv.venue, textAlign: TextAlign.center, style: TextStyle(color: ink, fontWeight: FontWeight.w600)),
            if (inv.address.isNotEmpty) Text(inv.address, textAlign: TextAlign.center, style: TextStyle(color: ink.withValues(alpha: 0.85), fontSize: 12)),
            if (inv.schedule.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final line in inv.schedule)
                Text(line, textAlign: TextAlign.center, style: TextStyle(color: ink.withValues(alpha: 0.9), fontSize: 13)),
            ],
            if (inv.message.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(inv.message, textAlign: TextAlign.center, style: TextStyle(color: ink, fontStyle: FontStyle.italic, height: 1.4)),
            ],
            const SizedBox(height: 16),
            // One plain-text code that any phone camera or Google Lens can read.
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(10),
              child: QrImageView(data: invitationReadableText(inv), size: 200, errorCorrectionLevel: QrErrorCorrectLevel.M, backgroundColor: Colors.white),
            ),
            const SizedBox(height: 6),
            Text(tr('grp_invite_scan_with'), style: TextStyle(color: ink.withValues(alpha: 0.7), fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

/// The PDF version of an invitation, with a vector QR code.
Future<Uint8List> invitationPdf(Invitation inv) async {
  final doc = pw.Document();
  final payload = invitationReadableText(inv);
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(48),
    build: (context) => pw.Column(
      mainAxisAlignment: pw.MainAxisAlignment.center,
      children: [
        pw.Text('${inv.bride} & ${inv.groom}', style: pw.TextStyle(fontSize: 28, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 12),
        pw.Text('${dayLabel(inv.date)}${inv.timings.isEmpty ? '' : '  ·  ${inv.timings}'}', style: const pw.TextStyle(fontSize: 14)),
        pw.SizedBox(height: 6),
        pw.Text(inv.venue, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        if (inv.address.isNotEmpty) pw.Text(inv.address, style: const pw.TextStyle(fontSize: 12)),
        if (inv.schedule.isNotEmpty) ...[
          pw.SizedBox(height: 14),
          for (final line in inv.schedule) pw.Text(line, style: const pw.TextStyle(fontSize: 12)),
        ],
        if (inv.message.isNotEmpty) ...[
          pw.SizedBox(height: 14),
          pw.Text(inv.message, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 12)),
        ],
        pw.SizedBox(height: 24),
        pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: payload, width: 180, height: 180),
        pw.SizedBox(height: 6),
        pw.Text(tr('qrs_pdf_scan'), style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
      ],
    ),
  ));
  return doc.save();
}

/// Creates or edits an invitation.
class InvitationForm extends StatefulWidget {
  const InvitationForm({super.key, this.initial});

  final Invitation? initial;

  @override
  State<InvitationForm> createState() => _InvitationFormState();
}

class _InvitationFormState extends State<InvitationForm> {
  late final _bride = TextEditingController(text: widget.initial?.bride ?? '');
  late final _groom = TextEditingController(text: widget.initial?.groom ?? '');
  late final _venue = TextEditingController(text: widget.initial?.venue ?? '');
  late final _address = TextEditingController(text: widget.initial?.address ?? '');
  late final _timings = TextEditingController(text: widget.initial?.timings ?? '');
  late final _schedule = TextEditingController(text: (widget.initial?.schedule ?? const []).join('\n'));
  late final _message = TextEditingController(text: widget.initial?.message ?? '');
  late DateTime _date = widget.initial?.date ?? DateTime.now().add(const Duration(days: 30));
  late LatLng? _point = widget.initial?.latitude == null || widget.initial?.longitude == null
      ? null
      : LatLng(widget.initial!.latitude!, widget.initial!.longitude!);
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    for (final c in [_bride, _groom, _venue, _address, _timings, _schedule, _message]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPoint() async {
    final pick = await Navigator.of(context).push<MapPick>(MaterialPageRoute(builder: (_) => MapPickerScreen(initial: _point)));
    if (pick == null || !mounted) return;
    setState(() => _point = pick.point);
  }

  void _save() {
    final bride = _bride.text.trim();
    final groom = _groom.text.trim();
    final venue = _venue.text.trim();
    final schedule = [for (final l in _schedule.text.split('\n')) if (l.trim().isNotEmpty) l.trim()];
    String? problem;
    if (bride.isEmpty || groom.isEmpty) {
      problem = tr('grp_invite_err_names');
    } else if (venue.isEmpty) {
      problem = tr('grp_invite_err_venue');
    } else if (schedule.length > 12) {
      problem = tr('grp_invite_err_schedule');
    }
    final draft = Invitation(
      id: widget.initial?.id ?? _id(),
      bride: bride,
      groom: groom,
      date: DateTime(_date.year, _date.month, _date.day),
      venue: venue,
      address: _address.text.trim(),
      timings: _timings.text.trim(),
      schedule: schedule,
      message: _message.text.trim(),
      latitude: _point?.latitude,
      longitude: _point?.longitude,
      template: widget.initial?.template ?? 0,
    );
    problem ??= payloadProblem(invitationReadableText(draft));
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.of(context).pop(draft);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), controller: _bride, autofocus: widget.initial == null, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: tr('grp_invite_bride'))),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _groom, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: tr('grp_invite_groom'))),
        const SizedBox(height: 12),
        DateSelector(label: tr('grp_invite_date'), value: _date, firstYear: DateTime.now().year, lastYear: DateTime.now().year + 5, onChanged: (d) => setState(() => _date = d)),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _timings, decoration: InputDecoration(label: MonovaFieldLabel(tr('grp_invite_timings')))),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _venue, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: tr('grp_invite_venue'))),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _address, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(label: MonovaFieldLabel(tr('grp_invite_address_opt')))),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _pickPoint,
          icon: const Icon(Icons.map_rounded, size: 18),
          label: Text(_point == null ? tr('grp_invite_pin_venue') : tr('grp_invite_pinned')),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _schedule,
          minLines: 3,
          maxLines: 6,
          decoration: InputDecoration(label: MonovaFieldLabel(tr('grp_invite_schedule')), hintText: tr('qrs_schedule_hint'), alignLabelWithHint: true),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _message, minLines: 2, maxLines: 4, decoration: InputDecoration(label: MonovaFieldLabel(tr('grp_invite_message_opt')), alignLabelWithHint: true)),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(widget.initial == null ? tr('grp_invite_create_btn') : tr('grp_invite_save_changes'))),
      ],
    );
  }
}
