import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/cloud.dart';
import '../../core/complaints.dart';
import '../../core/i18n.dart';
import '../../core/property_store.dart';
import '../../core/public_complaints.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// The page a room's QR code opens. The resident chooses one of two ways to send their complaint:
///  - WhatsApp: a message to the hostel with the room filled in. Their name and phone go only into that message.
///  - Monova directly: the complaint goes to the hostel's complaint list. No name or phone is sent with it.
class ComplaintFormPage extends StatefulWidget {
  const ComplaintFormPage({
    super.key,
    required this.code,
    required this.room,
    required this.floor,
    this.phone = '',
    this.hostelName = '',
  });

  /// Empty until QR complaints are turned on for the hostel. Then only the WhatsApp option is offered.
  final String code;

  /// Preselected room, only from codes printed before the one-code-per-hostel change. Empty otherwise.
  final String room;
  final int? floor;

  /// The hostel's WhatsApp number, digits only, from the QR link.
  final String phone;
  final String hostelName;

  @override
  State<ComplaintFormPage> createState() => _ComplaintFormPageState();
}

enum _Route { whatsapp, direct }

class _ComplaintFormPageState extends State<ComplaintFormPage> {
  String? _hostelName;
  String? _ownerUid;
  List<HostelRoom> _rooms = const [];
  late String _room = widget.room;
  late final int _floor = widget.floor ?? 0;
  final _roomText = TextEditingController();
  bool _loading = true;
  bool _sending = false;
  _Route? _route;
  String _category = complaintCategories.first;
  final _description = TextEditingController();
  final _name = TextEditingController();
  final _contact = TextEditingController();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }
  String? _ticket;
  String? _trackUrl;
  bool _whatsAppOpened = false;

  @override
  void initState() {
    super.initState();
    _hostelName = widget.hostelName.isEmpty ? null : widget.hostelName;
    _loadHostel();
  }

  /// The room the resident chose, or the typed room when the hostel has no list.
  String get _chosenRoom => _rooms.isEmpty ? _roomText.text.trim() : _room;

  /// Floor of the chosen room from the list; 0 for a typed room.
  int get _chosenFloor {
    if (_rooms.isEmpty) return 0;
    for (final r in _rooms) {
      if (r.number == _room) return r.floor;
    }
    return _floor;
  }

  @override
  void dispose() {
    _description.dispose();
    _name.dispose();
    _contact.dispose();
    _roomText.dispose();
    super.dispose();
  }

  /// Gets the hostel's name and owner for the direct route. Failure only disables that route.
  Future<void> _loadHostel() async {
    if (widget.code.isEmpty || !cloudReady) {
      setState(() => _loading = false);
      return;
    }
    try {
      final snap = await FirebaseFirestore.instance
          .collection('hostels')
          .doc(widget.code)
          .get();
      final data = snap.data();
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (data != null) {
          _hostelName = '${data['name'] ?? _hostelName ?? tr('prop_v_hostel')}';
          _ownerUid = '${data['ownerUid'] ?? ''}';
          _rooms = hostelRoomsFromStore(data['rooms']);
          if (_room.isEmpty && _rooms.isNotEmpty) _room = _rooms.first.number;
        }
      });
    } catch (e) {
      debugPrint('Complaint form could not load the hostel: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _directAvailable =>
      widget.code.isNotEmpty && _ownerUid != null && _ownerUid!.isNotEmpty;

  String get _hostel => _hostelName ?? tr('hm_the_hostel');

  Future<void> _sendWhatsApp() async {
    final problem = publicComplaintProblem(
      room: _chosenRoom,
      category: _category,
      description: _description.text,
    );
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final message = complaintMessage(
      hostel: _hostel,
      room: _chosenRoom,
      floorText: floorLabel(_chosenFloor),
      category: _category,
      description: _description.text.trim(),
      resident: _name.text.trim(),
    );
    final contact = _contact.text.trim();
    final text = contact.isEmpty ? message : '$message\nContact: $contact';
    final link = whatsappLink(widget.phone, text);
    if (link == null) {
      setState(
        () => _error = tr('grp_complaint_err_no_wa'),
      );
      return;
    }
    setState(() => _error = null);
    final opened = await launchUrl(
      Uri.parse(link),
      mode: LaunchMode.externalApplication,
    );
    if (!mounted) return;
    setState(() => _whatsAppOpened = opened);
  }

  Future<void> _sendDirect() async {
    final problem = publicComplaintProblem(
      room: _chosenRoom,
      category: _category,
      description: _description.text,
    );
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final owner = _ownerUid ?? '';
    if (owner.isEmpty) {
      setState(
        () => _error = tr('grp_complaint_err_no_direct'),
      );
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final random = math.Random.secure();
    final token = newTrackToken(random);
    final ticket = publicTicket(random);
    final now = DateTime.now().toIso8601String();
    try {
      // Only the room, floor, category, problem and dates are sent. No name or phone number.
      await FirebaseFirestore.instance.collection('complaints').doc(token).set({
        'hostel': widget.code,
        'ticket': ticket,
        'room': _chosenRoom,
        'floor': _chosenFloor,
        'category': _category,
        'description': _description.text.trim(),
        'status': ComplaintStatus.open.name,
        'createdAt': now,
        'updatedAt': now,
        'resolution': '',
        'ownerUid': owner,
      });
      if (!mounted) return;
      setState(() {
        _sending = false;
        _ticket = ticket;
        _trackUrl = trackLink(CloudConfig.hostingBase, token);
      });
    } on FirebaseException catch (e) {
      debugPrint('Complaint form could not send: ${e.code}');
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.code == 'resource-exhausted'
            ? tr('grp_complaint_err_busy')
            : tr('grp_complaint_err_failed');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('grp_complaint_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text(
            _hostel,
            style: TextStyle(
              color: c.ink,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 4),
          if (_rooms.isNotEmpty)
            Text(tr('grp_complaint_choose_room'), style: TextStyle(color: c.muted)),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_ticket != null) ...[
            Text(
              tr('grp_complaint_thanks'),
              style: TextStyle(
                color: c.ink,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              trf('grp_complaint_reference', {'ticket': _ticket}),
              style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
            ),
            Text(
              trf('grp_complaint_room_floor', {'room': _chosenRoom, 'floor': floorLabel(_chosenFloor)}),
              style: TextStyle(color: c.muted),
            ),
            const SizedBox(height: 6),
            Text(
              tr('grp_complaint_keep_link'),
              style: TextStyle(color: c.muted, height: 1.4),
            ),
            const SizedBox(height: 6),
            SelectableText(
              _trackUrl ?? '',
              style: TextStyle(color: c.accentStart, fontSize: 13),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                if (_trackUrl != null) {
                  await Clipboard.setData(ClipboardData(text: _trackUrl!));
                }
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(tr('grp_complaint_link_copied'))),
                  );
                }
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: Text(tr('grp_complaint_copy_link')),
            ),
          ] else if (_route == null) ...[
            Text(
              tr('grp_complaint_how_send'),
              style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            _RouteTile(
              icon: Icons.chat_rounded,
              title: tr('grp_complaint_by_wa'),
              text: widget.phone.isEmpty
                  ? tr('grp_complaint_wa_unavailable')
                  : tr('grp_complaint_wa_desc'),
              onTap: widget.phone.isEmpty
                  ? null
                  : () => setState(() {
                      _route = _Route.whatsapp;
                      _error = null;
                    }),
            ),
            const SizedBox(height: 10),
            _RouteTile(
              icon: Icons.send_rounded,
              title: tr('grp_complaint_direct_title'),
              text: tr('grp_complaint_direct_desc'),
              onTap: _directAvailable
                  ? () => setState(() {
                      _route = _Route.direct;
                      _error = null;
                    })
                  : null,
            ),
          ] else ...[
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => setState(() {
                    _route = null;
                    _error = null;
                    _whatsAppOpened = false;
                  }),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: Text(tr('grp_complaint_change')),
                ),
                const SizedBox(width: 4),
                Text(
                  _route == _Route.whatsapp
                      ? tr('grp_complaint_via_wa')
                      : tr('grp_complaint_direct_short'),
                  style: TextStyle(color: c.muted, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 22),
            if (_rooms.isNotEmpty)
              DropdownButtonFormField<String>(
                isDense: false,
                itemHeight: null,
                key: ValueKey('room-$_room'),
                initialValue: _room.isEmpty ? null : _room,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr('grp_complaint_your_room')),
                items: [
                  for (final r in _rooms)
                    DropdownMenuItem(
                      value: r.number,
                      child: Text(trf('grp_complaint_room_item', {'number': r.number, 'floor': floorLabel(r.floor)})),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _room = v ?? _room;
                  _error = null;
                }),
              )
            else
              TextField(onChanged: (_) => _clearError(), 
                controller: _roomText,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: tr('grp_complaint_room_number'),
                  helperText: tr('grp_complaint_room_helper'),
                ),
              ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              itemHeight: null,
              initialValue: _category,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: tr('grp_complaint_category'),
              ),
              items: [
                for (final cat in complaintCategories)
                  DropdownMenuItem(value: cat, child: Text(cat)),
              ],
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            const SizedBox(height: 12),
            TextField(onChanged: (_) => _clearError(), 
              controller: _description,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: tr('grp_complaint_describe'),
                hintText: tr('grp_complaint_describe_hint'),
              ),
            ),
            if (_route == _Route.whatsapp) ...[
              const SizedBox(height: 12),
              TextField(onChanged: (_) => _clearError(), 
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: tr('grp_complaint_your_name'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(onChanged: (_) => _clearError(), 
                controller: _contact,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: tr('grp_complaint_your_phone'),
                  helperText: tr('grp_complaint_phone_helper'),
                ),
              ),
            ] else ...[
              const SizedBox(height: 8),
              Text(
                tr('grp_complaint_direct_privacy'),
                style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
              ),
            ],
            FormErrorLine(_error, gap: 10),
            if (_route == _Route.whatsapp && _whatsAppOpened) ...[
              const SizedBox(height: 10),
              Text(
                tr('grp_complaint_wa_open'),
                style: TextStyle(color: c.ink, height: 1.4),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _sending
                  ? null
                  : (_route == _Route.whatsapp ? _sendWhatsApp : _sendDirect),
              child: Text(
                _route == _Route.whatsapp
                    ? tr('grp_complaint_open_wa')
                    : (_sending ? tr('grp_complaint_sending') : tr('grp_complaint_send_btn')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RouteTile extends StatelessWidget {
  const _RouteTile({
    required this.icon,
    required this.title,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final enabled = onTap != null;
    return Material(
      color: c.glassFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: enabled ? c.accentStart : c.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: enabled ? c.ink : c.muted,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      text,
                      style: TextStyle(
                        color: c.muted,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The page a resident opens from their status link. It shows the complaint's status and any resolution note.
class ComplaintStatusPage extends StatefulWidget {
  const ComplaintStatusPage({super.key, required this.token});

  final String token;

  @override
  State<ComplaintStatusPage> createState() => _ComplaintStatusPageState();
}

class _ComplaintStatusPageState extends State<ComplaintStatusPage> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!cloudReady || widget.token.length < 20) {
      setState(() {
        _loading = false;
        _error = tr('grp_complaint_err_bad_link');
      });
      return;
    }
    try {
      final snap = await FirebaseFirestore.instance
          .collection('complaints')
          .doc(widget.token)
          .get();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _data = snap.data();
        if (_data == null) _error = tr('grp_complaint_err_not_found');
      });
    } catch (e) {
      debugPrint('Status page could not load: $e');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = tr('grp_complaint_err_load');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final d = _data;
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('grp_complaint_status_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Text(_error!, style: TextStyle(color: c.ink, height: 1.45))
          else if (d != null) ...[
            Text(
              trf('grp_complaint_ref_line', {'ticket': d['ticket'] ?? ''}),
              style: TextStyle(
                color: c.ink,
                fontWeight: FontWeight.w800,
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              trf('grp_complaint_status_line', {'status': _statusText('${d['status'] ?? ''}')}),
              style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              trf('grp_complaint_room_cat', {'room': d['room'] ?? '', 'category': d['category'] ?? ''}),
              style: TextStyle(color: c.muted),
            ),
            const SizedBox(height: 4),
            Text(
              trf('grp_complaint_dates', {'created': _shortDate('${d['createdAt'] ?? ''}'), 'updated': _shortDate('${d['updatedAt'] ?? ''}')}),
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
            if ('${d['resolution'] ?? ''}'.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                tr('grp_complaint_what_done'),
                style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '${d['resolution']}',
                style: TextStyle(color: c.ink, height: 1.45),
              ),
            ],
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = null;
                });
                _load();
              },
              child: Text(tr('grp_complaint_refresh')),
            ),
          ],
        ],
      ),
    );
  }

  static String _statusText(String s) => switch (s) {
    'open' => tr('grp_complaint_st_received'),
    'acknowledged' => tr('grp_complaint_st_ack'),
    'inProgress' => tr('grp_complaint_st_progress'),
    'resolved' => tr('grp_complaint_st_resolved'),
    'closed' => tr('grp_complaint_st_closed'),
    _ => s,
  };

  static String _shortDate(String iso) {
    final t = DateTime.tryParse(iso);
    if (t == null) return '';
    final l = t.toLocal();
    return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year}';
  }
}
