import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/qr_parts.dart';
import '../../core/qr_payloads.dart';
import '../../core/qr_store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'qr_common.dart';
import '../../core/i18n.dart';

String _id() => DateTime.now().microsecondsSinceEpoch.toString();

String _clock(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// The guest list for one invitation: add guests, show each guest's QR code, and see attendance.
class GuestListScreen extends StatefulWidget {
  const GuestListScreen({super.key, required this.eventId});

  final String eventId;

  @override
  State<GuestListScreen> createState() => _GuestListScreenState();
}

class _GuestListScreenState extends State<GuestListScreen> {
  List<GuestRecord> _all = const [];
  String? _title;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final guests = await QrStore.loadGuests();
    final invites = await QrStore.loadInvitations();
    final match = invites.where((i) => i.id == widget.eventId).toList();
    if (mounted) setState(() {
      _all = guests;
      if (match.isNotEmpty) _title = '${match.first.bride} & ${match.first.groom}';
      _loaded = true;
    });
  }

  Future<void> _save(List<GuestRecord> next) async {
    setState(() => _all = next);
    await QrStore.saveGuests(next);
  }

  Future<void> _add() async {
    final g = await FormSheet.show<GuestRecord>(context, title: tr('grp_guest_add'), child: _GuestForm(eventId: widget.eventId));
    if (g == null) return;
    await _save([..._all, g]);
  }

  Future<void> _edit(GuestRecord g) async {
    final updated = await FormSheet.show<GuestRecord>(context, title: tr('grp_guest_edit'), child: _GuestForm(eventId: widget.eventId, initial: g));
    if (updated == null) return;
    await _save([for (final x in _all) x.id == g.id ? updated : x]);
  }

  Future<void> _delete(GuestRecord g) async {
    await _save([for (final x in _all) if (x.id != g.id) x]);
  }

  void _showQr(GuestRecord g) {
    FormSheet.show<void>(
      context,
      title: g.name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          QrCard(
            payload: g.payload,
            boundaryKey: GlobalKey(),
            title: g.name,
            subtitle: '${g.people == 1 ? tr('grp_guest_one_person') : trf('grp_people_count', {'n': g.people})} · ${tr('grp_guest_show_entrance')}',
            size: 200,
          ),
          const SizedBox(height: 10),
          Text(tr('grp_guest_code_note'), style: TextStyle(color: context.monova.muted, fontSize: 12, height: 1.4)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final guests = [for (final g in _all) if (g.eventId == widget.eventId) g];
    final s = attendanceFor(_all, widget.eventId);
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(_title ?? tr('grp_guest_list_title'))),
      floatingActionButton: _loaded
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/qr/scan/${widget.eventId}'),
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: Text(tr('grp_guest_checkin')),
            )
          : null,
      body: !_loaded
          ? const LoadingBox()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                MonovaCard(
                  gradient: c.hero,
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 18,
                    runSpacing: 10,
                    children: [
                      _Figure(label: tr('grp_guest_fig_invited'), value: '${s.invited} (${trf('grp_people_count', {'n': s.peopleInvited})})'),
                      _Figure(label: tr('grp_guest_fig_checked'), value: '${s.checkedIn} (${trf('grp_people_count', {'n': s.peopleIn})})'),
                      _Figure(label: tr('grp_guest_coming'), value: '${s.yes}'),
                      _Figure(label: tr('grp_guest_not_coming'), value: '${s.no}'),
                      _Figure(label: tr('grp_guest_not_replied'), value: '${s.unknown}'),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: Text(tr('grp_guest_add')),
                ),
                const SizedBox(height: 12),
                if (guests.isEmpty)
                  EmptyState(icon: Icons.groups_2_outlined, title: tr('grp_guest_none_title'), message: tr('grp_guest_none_msg'), actionLabel: tr('grp_guest_add_first'), onAction: _add)
                else
                  for (final g in guests) ...[
                    MonovaCard(
                      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                      onTap: () => _showQr(g),
                      child: Row(
                        children: [
                          Icon(g.checkedIn ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: g.checkedIn ? c.income : c.muted),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(g.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(
                                  '${g.people == 1 ? tr('grp_guest_one_person') : trf('grp_people_count', {'n': g.people})} · ${_rsvpText(g.rsvp)}'
                                  '${g.checkedIn ? ' · ${trf('grp_guest_in_at', {'time': _clock(g.checkedInAt!)})}' : ''}',
                                  style: TextStyle(color: c.muted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          IconButton(tooltip: tr('grp_edit'), icon: Icon(Icons.edit_outlined, color: c.accentStart), onPressed: () => _edit(g)),
                          IconButton(tooltip: tr('common_delete'), icon: Icon(Icons.delete_outline_rounded, color: c.muted), onPressed: () => _delete(g)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
    );
  }

  static String _rsvpText(String rsvp) => switch (rsvp) {
        'yes' => tr('grp_guest_coming'),
        'no' => tr('grp_guest_not_coming'),
        _ => tr('grp_guest_not_replied'),
      };
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }
}

class _GuestForm extends StatefulWidget {
  const _GuestForm({required this.eventId, this.initial});

  final String eventId;
  final GuestRecord? initial;

  @override
  State<_GuestForm> createState() => _GuestFormState();
}

class _GuestFormState extends State<_GuestForm> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _phone = TextEditingController(text: widget.initial?.phone ?? '');
  late final _people = TextEditingController(text: '${widget.initial?.people ?? 1}');
  late String _rsvp = widget.initial?.rsvp ?? 'unknown';
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _people.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final people = int.tryParse(_people.text.trim()) ?? 0;
    if (name.isEmpty) {
      setState(() => _error = tr('grp_guest_err_name'));
      return;
    }
    if (people < 1 || people > 20) {
      setState(() => _error = tr('grp_guest_err_people'));
      return;
    }
    final base = widget.initial;
    Navigator.of(context).pop(GuestRecord(
      id: base?.id ?? _id(),
      eventId: widget.eventId,
      name: name,
      phone: _phone.text.trim(),
      rsvp: _rsvp,
      checkedInAt: base?.checkedInAt,
      people: people,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), controller: _name, autofocus: widget.initial == null, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: tr('grp_guest_name_label'))),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: tr('grp_guest_mobile_opt'))),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), controller: _people, keyboardType: TextInputType.number, decoration: InputDecoration(label: MonovaFieldLabel(tr('grp_guest_people_admits')))),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          isExpanded: true,
          isDense: false,
          itemHeight: null,
          initialValue: _rsvp,
          decoration: InputDecoration(label: MonovaFieldLabel(tr('grp_guest_rsvp'))),
          items: [
            DropdownMenuItem(value: 'unknown', child: Text(tr('grp_guest_not_replied_yet'))),
            DropdownMenuItem(value: 'yes', child: Text(tr('grp_guest_coming'))),
            DropdownMenuItem(value: 'no', child: Text(tr('grp_guest_not_coming'))),
          ],
          onChanged: (v) => setState(() => _rsvp = v ?? _rsvp),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(tr('grp_guest_save'))),
      ],
    );
  }
}

/// Scans a code. With an event, a guest code checks that guest in once; any other code is shown for the user to confirm.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, this.eventId});

  final String? eventId;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _controller = MobileScannerController();
  String? _lastRaw;
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _showing = false;
  final _parts = PartCollector();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_showing) return;
    final raw = capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
    if (raw == null || raw.isEmpty) return;
    final now = DateTime.now();
    final repeated = raw == _lastRaw && now.difference(_lastAt).inSeconds < 2;
    _lastRaw = raw;
    _lastAt = now;
    if (repeated) return;
    // A long message comes as several codes: collect them, and act only when all of them are read.
    final whole = _parts.add(raw);
    if (whole == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(trf('grp_guest_read_code', {'read': _parts.read, 'total': _parts.total})), duration: const Duration(seconds: 2)),
        );
      }
      return;
    }
    _showing = true;
    try {
      final eventId = widget.eventId;
      final guestCode = parseGuestPayload(whole);
      if (eventId != null && guestCode != null && guestCode.eventId == eventId) {
        await _checkIn(eventId, guestCode.guestId, now);
      } else {
        if (mounted) await showScanResult(context, whole);
      }
    } finally {
      _lastAt = DateTime.now();
      _showing = false;
    }
  }

  Future<void> _checkIn(String eventId, String guestId, DateTime now) async {
    final guests = await QrStore.loadGuests();
    final result = checkInGuest(guests, eventId, guestId, now);
    if (result.outcome == CheckInOutcome.checkedIn) {
      await QrStore.saveGuests(result.guests);
    }
    if (!mounted) return;
    final name = result.guest?.name ?? tr('grp_guest_unknown');
    final (title, message, color) = switch (result.outcome) {
      CheckInOutcome.checkedIn => (tr('grp_guest_in_title'), trf('grp_guest_in_msg', {'name': name}), context.monova.income),
      CheckInOutcome.alreadyCheckedIn => (tr('grp_guest_already_title'), trf('grp_guest_already_msg', {'name': name, 'time': _clock(result.guest!.checkedInAt!)}), context.monova.warning),
      CheckInOutcome.notOnList => (tr('grp_guest_not_on_list'), tr('grp_guest_not_on_list_msg'), context.monova.expense),
    };
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w800)),
        content: Text(message),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('grp_ok')))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final checking = widget.eventId != null;
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(checking ? tr('grp_guest_checkin') : tr('grp_qr_scan_title'))),
      body: Column(
        children: [
          Expanded(
            child: ClipRRect(
              child: MobileScanner(
                controller: _controller,
                onDetect: _onDetect,
                errorBuilder: (context, error) => Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      '${tr('grp_guest_camera_err')}\n\n$error',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              checking
                  ? tr('grp_guest_point_guest')
                  : tr('grp_guest_point_code'),
              textAlign: TextAlign.center,
              style: TextStyle(color: context.monova.muted),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showScanResult(BuildContext context, String raw) async {
  final info = classifyScan(raw);
  final title = switch (info.kind) {
    ScanKind.location => tr('grp_qr_location'),
    ScanKind.web => tr('grp_qr_k_web'),
    ScanKind.text when info.title == 'Text' => tr('grp_qr_k_text'),
    _ => info.title,
  };
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final c = ctx.monova;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
              const SizedBox(height: 8),
              Text(info.detail, style: TextStyle(color: c.muted, height: 1.4)),
              const SizedBox(height: 16),
              if (info.openable && info.url != null)
                FilledButton.icon(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: ctx,
                      builder: (d) => AlertDialog(
                        scrollable: true,
                        title: Text(tr('grp_guest_open_q')),
                        content: Text(info.url!),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('common_cancel'))),
                          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('grp_guest_open'))),
                        ],
                      ),
                    );
                    if (ok == true) {
                      final uri = Uri.tryParse(info.url!);
                      if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  },
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: Text(info.kind == ScanKind.location ? tr('grp_guest_open_map') : tr('grp_guest_open_link')),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: raw));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('grp_guest_copied'))));
                },
                icon: const Icon(Icons.copy_rounded),
                label: Text(tr('grp_guest_copy_scanned')),
              ),
              const SizedBox(height: 8),
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('grp_guest_close'))),
            ],
          ),
        ),
      );
    },
  );
}
