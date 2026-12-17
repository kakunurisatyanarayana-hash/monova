import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/complaint_store.dart';
import '../../core/cloud.dart';
import '../../core/cloud_sync.dart';
import '../../core/hostel_publish.dart';
import '../../core/public_complaints.dart';
import '../../core/complaints.dart';
import '../../core/notification_store.dart';
import '../../core/notifications.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/i18n_property.dart';
import '../../core/input_rules.dart';
import '../../core/property_store.dart';
import '../../core/share_text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'complaint_status_tiles.dart';

/// The hostel hub: the owner's summary of beds, complaints and feedback, with the things to do next.
class HostelHubScreen extends StatefulWidget {
  const HostelHubScreen({super.key, required this.id});

  final String id;

  @override
  State<HostelHubScreen> createState() => _HostelHubScreenState();
}

class _HostelHubScreenState extends State<HostelHubScreen> {
  PropertyBook? _book;
  List<Complaint> _complaints = const [];
  List<ResidentFeedback> _feedback = const [];
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final book = await PropertyStore.load();
      final complaints = await ComplaintStore.loadComplaints();
      final feedback = await ComplaintStore.loadFeedback();
      if (!mounted) return;
      setState(() {
        _book = book;
        _complaints = complaints;
        _feedback = feedback;
      });
    } catch (e) {
      debugPrint('Hostel hub load failed: $e');
      if (mounted) setState(() => _error = e);
    }
  }

  /// Turns on QR complaints for this hostel, with the current room list. Needs a verified owner account.
  Future<void> _publishQr(Property property, List<HostelRoom> rooms) async {
    try {
      final code = await HostelPublish.publish(
        propertyId: property.id,
        name: property.name,
        rooms: rooms,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('prop_qr_on_print')),
          ),
        );
      }
      debugPrint('Hostel code published: $code');
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  /// Sends the current room list online, so the complaint form shows the rooms as they are now.
  Future<void> _syncRooms(Property property, List<HostelRoom> rooms) async {
    try {
      final updated = await HostelPublish.syncRooms(
        propertyId: property.id,
        rooms: rooms,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(updated
            ? tr('prop_rooms_updated')
            : tr('prop_qr_turn_on_first')),
      ));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  /// Shows the one QR code for the whole hostel. Residents choose their room on the form, so it serves every room.
  Future<void> _showHostelQr(Property property, List<Room> rooms) async {
    final code = await HostelPublish.codeFor(property.id);
    final list = [
      for (final r in [...rooms]
        ..sort((a, b) => a.floor != b.floor
            ? a.floor.compareTo(b.floor)
            : a.number.compareTo(b.number)))
        (number: r.number, floor: r.floor),
    ];
    if (!mounted) return;
    await FormSheet.show<void>(
      context,
      title: tr('prop_qr_code_title'),
      child: HostelQrSheet(
        property: property,
        rooms: list,
        hostelCode: code,
        onTurnOn: () => _publishQr(property, list),
        onUpdateRooms: () => _syncRooms(property, list),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final book = _book;
    if (_error != null) {
      return Scaffold(
        body: EmptyState(
          icon: Icons.error_outline_rounded,
          title: tr('prop_hostel_open_err'),
          message: tr('prop_nothing_changed_try'),
        ),
      );
    }
    if (book == null) return const Scaffold(body: LoadingBox());
    final property = book.propertyById(widget.id);
    if (property == null) {
      return Scaffold(
        body: EmptyState(
          icon: Icons.search_off_rounded,
          title: tr('prop_not_found'),
          message: tr('prop_may_be_deleted'),
        ),
      );
    }
    final rooms = book.roomsOf(property.id);
    final summary = summarizeProperty(property.id, book, DateTime.now());
    final totalBeds = rooms.fold<int>(0, (t, r) => t + r.beds);
    final occupied = summary.rooms.fold<int>(0, (t, s) => t + s.occupiedBeds);
    // Same count as the Rooms tab: beds in rooms under maintenance are not free.
    final vacant = summary.availableBeds;
    final occupancy = totalBeds == 0 ? 0 : (occupied * 100 / totalBeds).round();
    final mine = [
      for (final x in _complaints)
        if (x.propertyId == property.id) x,
    ];
    final counts = ComplaintCounts.of(mine);
    final myFeedback = [
      for (final f in _feedback)
        if (f.propertyId == property.id) f,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final maintenance = rooms.where((r) => r.maintenance).length;

    return Scaffold(
      appBar: AppBar(title: Text(property.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text(
            tr('prop_hub_intro'),
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          EqualTileGrid(
            minTileWidth: 150,
            tileHeight: 92,
            children: [
              _Stat(label: tr('prop_floors'), value: '${property.floors}', c: c),
              _Stat(label: tr('prop_rooms_label'), value: '${rooms.length}', c: c),
              _Stat(label: tr('prop_total_beds'), value: '$totalBeds', c: c),
              _Stat(label: tr('prop_occupied_beds'), value: '$occupied', c: c),
              _Stat(label: tr('prop_vacant_beds'), value: '$vacant', c: c),
              _Stat(label: tr('prop_occupancy'), value: '$occupancy%', c: c),
              _Stat(
                label: tr('prop_pending_complaints'),
                value: '${counts.pending}',
                c: c,
                alert: counts.pending > 0,
              ),
              _Stat(
                label: tr('prop_maint_rooms'),
                value: '$maintenance',
                c: c,
              ),
            ],
          ),
          const SizedBox(height: 16),
          SectionTitle(tr('prop_do_next')),
          const SizedBox(height: 8),
          EqualTileGrid(
            minTileWidth: 150,
            tileHeight: 64,
            children: [
              _Action(
                icon: Icons.apartment_rounded,
                label: tr('prop_floors_rooms'),
                onTap: () => context.push('/property/${property.id}'),
              ),
              _Action(
                icon: Icons.person_add_alt_rounded,
                label: tr('prop_add_resident'),
                onTap: () => context.push('/property/${property.id}'),
              ),
              _Action(
                icon: Icons.report_problem_outlined,
                label: counts.pending > 0
                    ? trf('prop_complaints_pending', {'n': counts.pending})
                    : tr('prop_complaints'),
                alert: counts.pending > 0,
                onTap: () =>
                    context.push('/property/${property.id}/complaints'),
              ),
              _Action(
                icon: Icons.rate_review_outlined,
                label: tr('prop_reviews_suggestions'),
                onTap: () => context.push('/property/${property.id}/feedback'),
              ),
              _Action(
                icon: Icons.qr_code_2_rounded,
                label: tr('prop_qr_code_title'),
                onTap: () => _showHostelQr(property, rooms),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SectionTitle(tr('prop_vacancies')),
          const SizedBox(height: 8),
          _VacancyPanel(
            propertyId: property.id,
            rooms: summary.rooms,
            openByRoom: openComplaintsByRoom(mine),
          ),
          const SizedBox(height: 16),
          SectionTitle(tr('prop_complaints')),
          const SizedBox(height: 8),
          ComplaintStatusTiles(
            complaints: mine,
            onPick: (_) => context.push('/property/${property.id}/complaints'),
          ),
          const SizedBox(height: 16),
          SectionTitle(tr('prop_recent_reviews')),
          const SizedBox(height: 8),
          if (myFeedback.isEmpty)
            MonovaCard(
              padding: const EdgeInsets.all(14),
              child: Text(
                tr('prop_feedback_none_msg'),
                style: TextStyle(color: c.muted, height: 1.4),
              ),
            )
          else
            for (final f in myFeedback.take(5)) _FeedbackTile(item: f),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.c,
    this.alert = false,
  });

  final String label;
  final String value;
  final MonovaColors c;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    return MonovaCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: alert ? c.expense : c.ink,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(color: c.muted, fontSize: 12, height: 1.25),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.alert = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Shown in red, for example when complaints are waiting.
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final color = alert ? c.expense : c.accentStart;
    return MonovaCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: alert ? c.expense : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Open complaints per room number, for marking rooms in red.
Map<String, int> openComplaintsByRoom(List<Complaint> complaints) {
  final out = <String, int>{};
  for (final x in complaints) {
    if (x.isOpen) out[x.roomNumber] = (out[x.roomNumber] ?? 0) + 1;
  }
  return out;
}

/// Vacancies on the hub: filter chips and the matching rooms. Tapping a room opens it on the property page.
class _VacancyPanel extends StatefulWidget {
  const _VacancyPanel({
    required this.propertyId,
    required this.rooms,
    required this.openByRoom,
  });

  final String propertyId;
  final List<RoomSnapshot> rooms;
  final Map<String, int> openByRoom;

  @override
  State<_VacancyPanel> createState() => _VacancyPanelState();
}

class _VacancyPanelState extends State<_VacancyPanel> {
  static const _filters = [
    'All rooms',
    'Vacant rooms',
    'Rooms with vacant beds',
    'Occupied rooms',
    'Fully occupied',
    'Reserved',
    'Under maintenance',
  ];
  String _filter = 'All rooms';
  int? _floor;

  static bool _matches(RoomSnapshot s, String f) => switch (f) {
    'Vacant rooms' =>
      !s.hasOccupants && !s.room.maintenance && !s.room.unavailable,
    'Rooms with vacant beds' => s.availableBeds > 0,
    'Occupied rooms' => s.hasOccupants,
    'Fully occupied' => s.status == RoomStatus.fullyOccupied,
    'Reserved' => s.status == RoomStatus.reserved,
    'Under maintenance' => s.room.maintenance,
    _ => true,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    // Room numbers only, grouped by floor. Tapping a number opens the room on the property page.
    final rooms = [...widget.rooms]
      ..sort((a, b) => a.room.floor != b.room.floor
          ? a.room.floor.compareTo(b.room.floor)
          : a.room.number.compareTo(b.room.number));
    // One compact tile per room, in floor and room order. Tapping a tile opens the property page.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in rooms)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => context.push('/property/${widget.propertyId}'),
                child: Container(
                  width: 64,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color:
                        (((widget.openByRoom[s.room.number] ?? 0) > 0)
                                ? c.expense
                                : (s.availableBeds > 0 ? c.income : c.muted))
                            .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    s.room.number,
                    style: TextStyle(
                      color: (widget.openByRoom[s.room.number] ?? 0) > 0
                          ? c.expense
                          : (s.availableBeds > 0 ? c.income : c.muted),
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          tr('prop_vacancy_legend'),
          style: TextStyle(color: c.muted, fontSize: 11),
        ),
      ],
    );
  }
}

class _CountRow extends StatelessWidget {
  const _CountRow({required this.label, required this.value, required this.c});

  final String label;
  final int value;
  final MonovaColors c;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: c.ink)),
          ),
          Text(
            '$value',
            style: TextStyle(color: c.ink, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _FeedbackTile extends StatelessWidget {
  const _FeedbackTile({required this.item});

  final ResidentFeedback item;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: MonovaCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${propLabel(feedbackKindLabel(item.kind))} · ${item.residentName} · ${dayLabel(item.createdAt)}',
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
            if (item.rating > 0)
              Text(
                '${'★' * item.rating}${'☆' * (5 - item.rating)}',
                style: TextStyle(color: c.accentStart),
              ),
            const SizedBox(height: 4),
            Text(item.text, style: TextStyle(color: c.ink, height: 1.4)),
            if (item.ownerReply.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                trf('prop_owner_reply', {'text': item.ownerReply}),
                style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Complaints

/// Owner's complaint list: filter by status, category and floor, register new ones, and update each one.
class ComplaintsScreen extends StatefulWidget {
  const ComplaintsScreen({super.key, required this.id});

  final String id;

  @override
  State<ComplaintsScreen> createState() => _ComplaintsScreenState();
}

class _ComplaintsScreenState extends State<ComplaintsScreen> {
  PropertyBook? _book;
  List<Complaint> _all = const [];
  ComplaintStatus? _status;
  String? _category;
  int? _floor;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // Sync in the background when the list opens. The list updates by itself once new complaints arrive.
    AutoSync.run();
    final book = await PropertyStore.load();
    final all = await ComplaintStore.loadComplaints();
    if (!mounted) return;
    setState(() {
      _book = book;
      _all = all;
      _loaded = true;
    });
  }

  Future<void> _save(List<Complaint> next) async {
    await ComplaintStore.saveComplaints(next);
    if (!mounted) return;
    setState(() => _all = next);
  }

  Future<void> _register(Property property) async {
    final book = _book;
    if (book == null) return;
    await FormSheet.show<void>(
      context,
      title: tr('prop_register_complaint'),
      child: _NewComplaintForm(
        property: property,
        rooms: book.roomsOf(property.id),
        existing: _all,
        onSave: (c) async {
          await _save([c, ..._all]);
        },
      ),
    );
  }

  Future<void> _open(Property property, Complaint c) async {
    await FormSheet.show<void>(
      context,
      title: trf('prop_complaint_ticket', {'t': c.ticket}),
      child: _ComplaintDetail(
        complaint: c,
        hostel: property.name,
        hostelPhone: property.phone,
        onChanged: (updated) async {
          await _save([for (final x in _all) x.id == updated.id ? updated : x]);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final book = _book;
    if (!_loaded || book == null) return const Scaffold(body: LoadingBox());
    final property = book.propertyById(widget.id);
    if (property == null) {
      return Scaffold(
        body: EmptyState(
          icon: Icons.search_off_rounded,
          title: tr('prop_not_found'),
          message: tr('prop_may_be_deleted'),
        ),
      );
    }
    final mine = [
      for (final x in _all)
        if (x.propertyId == property.id) x,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final shown = mine.where((x) {
      if (_status != null && x.status != _status) return false;
      if (_category != null && x.category != _category) return false;
      if (_floor != null && x.floor != _floor) return false;
      return true;
    }).toList();
    final counts = ComplaintCounts.of(mine);
    final floors = {for (final x in mine) x.floor}.toList()..sort();

    return Scaffold(
      appBar: AppBar(title: Text(tr('prop_complaints'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _register(property),
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('prop_register')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          ComplaintStatusTiles(
            complaints: mine,
            selected: _status,
            onPick: (s) => setState(() => _status = _status == s ? null : s),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text(tr('prop_all_status')),
                selected: _status == null,
                onSelected: (_) => setState(() => _status = null),
              ),
              for (final s in ComplaintStatus.values)
                ChoiceChip(
                  label: Text(propLabel(complaintStatusLabel(s))),
                  selected: _status == s,
                  onSelected: (_) => setState(() => _status = s),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  key: ValueKey('cat-$_category'),
                  initialValue: _category,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: tr('prop_category')),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(tr('prop_all_categories')),
                    ),
                    for (final cat in complaintCategories)
                      DropdownMenuItem<String?>(value: cat, child: Text(propLabel(cat))),
                  ],
                  onChanged: (v) => setState(() => _category = v),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<int?>(
                  key: ValueKey('floor-$_floor'),
                  initialValue: _floor,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: tr('prop_floor')),
                  items: [
                    DropdownMenuItem<int?>(
                      value: null,
                      child: Text(tr('prop_all_floors')),
                    ),
                    for (final f in floors)
                      DropdownMenuItem<int?>(
                        value: f,
                        child: Text(floorLabel(f)),
                      ),
                  ],
                  onChanged: (v) => setState(() => _floor = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (shown.isEmpty)
            MonovaCard(
              padding: const EdgeInsets.all(16),
              child: Text(
                mine.isEmpty
                    ? tr('prop_no_complaints_msg')
                    : tr('prop_no_match_filters'),
                style: TextStyle(color: c.muted, height: 1.4),
              ),
            )
          else
            for (final x in shown)
              _ComplaintRow(complaint: x, onTap: () => _open(property, x)),
        ],
      ),
    );
  }
}

class _ComplaintRow extends StatelessWidget {
  const _ComplaintRow({required this.complaint, required this.onTap});

  final Complaint complaint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final x = complaint;
    final color = x.isOpen ? c.expense : c.income;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: MonovaCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${propLabel(x.category)} · ${tr('prop_room_word')} ${x.roomNumber}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${floorLabel(x.floor)} · ${x.residentName} · ${dayLabel(x.createdAt)}',
                    style: TextStyle(color: c.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    x.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.ink, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              children: [
                Text(
                  x.ticket,
                  style: TextStyle(
                    color: c.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    propLabel(complaintStatusLabel(x.status)),
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Registers a complaint that arrived by WhatsApp, a call, or in person. Warns when the same problem is already open.
class _NewComplaintForm extends StatefulWidget {
  const _NewComplaintForm({
    required this.property,
    required this.rooms,
    required this.existing,
    required this.onSave,
  });

  final Property property;
  final List<Room> rooms;
  final List<Complaint> existing;
  final Future<void> Function(Complaint) onSave;

  @override
  State<_NewComplaintForm> createState() => _NewComplaintFormState();
}

class _NewComplaintFormState extends State<_NewComplaintForm> {
  Room? _room;
  String _category = complaintCategories.first;
  String _source = complaintSources.first;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _description = TextEditingController();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }
  bool _confirmDuplicate = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _description.dispose();
    super.dispose();
  }

  Complaint? get _duplicate => _room == null
      ? null
      : duplicateOf(
          widget.existing,
          propertyId: widget.property.id,
          roomNumber: _room!.number,
          category: _category,
        );

  Future<void> _submit() async {
    final room = _room;
    final problem = room == null
        ? tr('prop_err_choose_room')
        : _name.text.trim().isEmpty
        ? tr('prop_err_resident_name')
        : _description.text.trim().length < 5
        ? tr('prop_err_describe')
        : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final dup = _duplicate;
    if (dup != null && !_confirmDuplicate) {
      setState(() {
        _error = trf('prop_err_dup', {'t': dup.ticket});
        _confirmDuplicate = true;
      });
      return;
    }
    final random = math.Random();
    final now = DateTime.now();
    final complaint = Complaint(
      id: now.microsecondsSinceEpoch.toString(),
      ticket: newTicketRef(random),
      propertyId: widget.property.id,
      roomNumber: room!.number,
      floor: room.floor,
      residentName: _name.text.trim(),
      residentPhone: _phone.text.trim(),
      category: _category,
      description: _description.text.trim(),
      source: _source,
      createdAt: now,
    );
    await widget.onSave(complaint);
    await queueComplaintForSync(complaint, (_) {});
    await NotificationStore.add(
      AppNotification(
        id: 'complaint|${complaint.id}|open',
        kind: NotificationKind.complaint,
        title: trf('prop_notif_new_title', {'t': complaint.ticket}),
        body: trf('prop_notif_body', {'room': complaint.roomNumber, 'cat': propLabel(complaint.category)}),
        createdAt: now,
        route: '/property/${complaint.propertyId}/complaints',
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final rooms = [...widget.rooms]
      ..sort(
        (a, b) => a.floor != b.floor
            ? a.floor.compareTo(b.floor)
            : a.number.compareTo(b.number),
      );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<Room>(
          key: ValueKey('room-${_room?.id}'),
          initialValue: _room,
          isExpanded: true,
          decoration: InputDecoration(labelText: tr('prop_room_req')),
          items: [
            for (final r in rooms)
              DropdownMenuItem(
                value: r,
                child: Text(trf('prop_floor_room', {'floor': floorLabel(r.floor), 'n': r.number})),
              ),
          ],
          onChanged: (v) => setState(() {
            _room = v;
            _confirmDuplicate = false;
            _error = null;
          }),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: tr('prop_resident_name_req')),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _phone,
          keyboardType: TextInputType.phone,
          inputFormatters: phoneFormatters,
          decoration: InputDecoration(
            labelText: tr('prop_contact_opt'),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _category,
          isExpanded: true,
          decoration: InputDecoration(labelText: tr('prop_category')),
          items: [
            for (final cat in complaintCategories)
              DropdownMenuItem(value: cat, child: Text(propLabel(cat))),
          ],
          onChanged: (v) => setState(() {
            _category = v ?? _category;
            _confirmDuplicate = false;
          }),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _description,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: tr('prop_problem_req'),
            hintText: tr('prop_problem_hint'),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _source,
          isExpanded: true,
          decoration: InputDecoration(labelText: tr('prop_how_arrived')),
          items: [
            for (final s in complaintSources)
              DropdownMenuItem(value: s, child: Text(propLabel(s))),
          ],
          onChanged: (v) => setState(() => _source = v ?? _source),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _submit,
          child: Text(
            _confirmDuplicate ? tr('prop_register_anyway') : tr('prop_register_complaint'),
          ),
        ),
      ],
    );
  }
}

/// One complaint: its status, who it is assigned to, internal notes, resolution, history, and a WhatsApp reply.
class _ComplaintDetail extends StatefulWidget {
  const _ComplaintDetail({
    required this.complaint,
    required this.hostel,
    required this.hostelPhone,
    required this.onChanged,
  });

  final Complaint complaint;
  final String hostel;
  final String hostelPhone;
  final Future<void> Function(Complaint) onChanged;

  @override
  State<_ComplaintDetail> createState() => _ComplaintDetailState();
}

class _ComplaintDetailState extends State<_ComplaintDetail> {
  late Complaint _c = widget.complaint;
  final _assign = TextEditingController();
  final _note = TextEditingController();
  final _resolution = TextEditingController();

  @override
  void initState() {
    super.initState();
    _assign.text = _c.assignedTo;
    _resolution.text = _c.resolution;
  }

  @override
  void dispose() {
    _assign.dispose();
    _note.dispose();
    _resolution.dispose();
    super.dispose();
  }

  Future<void> _store(Complaint next) async {
    final statusChanged = next.status != _c.status;
    setState(() => _c = next);
    await widget.onChanged(next);
    if (statusChanged) {
      await queueComplaintForSync(next, (_) {});
      await NotificationStore.add(
        AppNotification(
          id: 'complaint|${next.id}|${next.status.name}',
          kind: NotificationKind.complaint,
          title: trf('prop_notif_status_title', {'t': next.ticket, 's': propLabel(complaintStatusLabel(next.status))}),
          body: trf('prop_notif_body', {'room': next.roomNumber, 'cat': propLabel(next.category)}),
          createdAt: DateTime.now(),
          route: '/property/${next.propertyId}/complaints',
        ),
      );
    }
  }

  Future<void> _advance() async {
    final to = nextStatus(_c.status);
    if (to == null) return;
    final now = DateTime.now();
    await _store(
      _c.copyWith(
        status: to,
        updatedAt: now,
        history: [
          ..._c.history,
          StatusChange(at: now, from: _c.status, to: to, note: ''),
        ],
      ),
    );
  }

  Future<void> _addNote() async {
    final t = _note.text.trim();
    if (t.isEmpty) return;
    final now = DateTime.now();
    _note.clear();
    await _store(
      _c.copyWith(
        internalNotes: [
          ..._c.internalNotes,
          StatusChange(at: now, from: null, to: _c.status, note: t),
        ],
        updatedAt: now,
      ),
    );
  }

  Future<void> _saveAssignment() async {
    await _store(
      _c.copyWith(assignedTo: _assign.text.trim(), updatedAt: DateTime.now()),
    );
  }

  Future<void> _saveResolution() async {
    final now = DateTime.now();
    await _store(
      _c.copyWith(resolution: _resolution.text.trim(), updatedAt: now),
    );
  }

  Future<void> _sendUpdate() async {
    final link = whatsappLink(
      _c.residentPhone,
      complaintUpdateMessage(_c, hostel: widget.hostel),
    );
    if (link == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr('prop_no_contact_msg'),
            ),
          ),
        );
      }
      return;
    }
    await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final next = nextStatus(_c.status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          trf('prop_detail_head', {'cat': propLabel(_c.category), 'floor': floorLabel(_c.floor), 'n': _c.roomNumber}),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        const SizedBox(height: 4),
        Text(
          '${_c.residentName}${_c.residentPhone.isEmpty ? '' : ' · ${_c.residentPhone}'}',
          style: TextStyle(color: c.muted),
        ),
        const SizedBox(height: 6),
        Text(_c.description, style: TextStyle(color: c.ink, height: 1.4)),
        const SizedBox(height: 6),
        Text(
          trf('prop_ref_line', {'ticket': _c.ticket, 'source': propLabel(_c.source), 'date': dayLabel(_c.createdAt)}),
          style: TextStyle(color: c.muted, fontSize: 12),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                trf('prop_status_line', {'s': propLabel(complaintStatusLabel(_c.status))}),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (next != null)
              FilledButton(
                onPressed: _advance,
                child: Text(trf('prop_mark_status', {'s': propLabel(complaintStatusLabel(next)).toLowerCase()})),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _assign,
                decoration: InputDecoration(
                  labelText: tr('prop_assigned_to'),
                  hintText: tr('prop_assigned_hint'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: _saveAssignment,
              child: Text(tr('common_save')),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _note,
                decoration: InputDecoration(
                  labelText: tr('prop_internal_note'),
                  helperText: tr('prop_internal_note_help'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton(onPressed: _addNote, child: Text(tr('prop_add'))),
          ],
        ),
        for (final n in _c.internalNotes)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '${dayLabel(n.at)}: ${n.note}',
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
          ),
        const SizedBox(height: 14),
        TextField(
          controller: _resolution,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: tr('prop_resolution'),
            helperText: tr('prop_resolution_help'),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _saveResolution,
          child: Text(tr('prop_save_resolution')),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _sendUpdate,
          icon: const Icon(Icons.chat_rounded, size: 18),
          label: Text(tr('prop_open_wa_update')),
        ),
        const SizedBox(height: 14),
        Text(tr('prop_history'), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (_c.history.isEmpty)
          Text(
            trf('prop_registered_as', {'s': propLabel(complaintStatusLabel(ComplaintStatus.open))}),
            style: TextStyle(color: c.muted, fontSize: 12),
          )
        else
          for (final h in _c.history)
            Text(
              '${dayLabel(h.at)}: ${h.from == null ? '' : '${propLabel(complaintStatusLabel(h.from!))} → '}${propLabel(complaintStatusLabel(h.to))}',
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Feedback

/// Reviews, suggestions and maintenance requests. Entries are kept as written; the owner can only add a reply.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key, required this.id});

  final String id;

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  PropertyBook? _book;
  List<ResidentFeedback> _all = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final book = await PropertyStore.load();
    final all = await ComplaintStore.loadFeedback();
    if (!mounted) return;
    setState(() {
      _book = book;
      _all = all;
      _loaded = true;
    });
  }

  Future<void> _record(Property property) async {
    await FormSheet.show<void>(
      context,
      title: tr('prop_record_feedback'),
      child: _FeedbackForm(
        propertyId: property.id,
        existing: _all,
        onSave: (f) async {
          final next = [f, ..._all];
          await ComplaintStore.saveFeedback(next);
          if (mounted) setState(() => _all = next);
        },
      ),
    );
  }

  Future<void> _reply(ResidentFeedback f) async {
    await FormSheet.show<void>(
      context,
      title: tr('prop_reply'),
      child: _ReplyForm(
        initial: f.ownerReply,
        onSave: (text) async {
          final next = [
            for (final x in _all) x.id == f.id ? x.withReply(text) : x,
          ];
          await ComplaintStore.saveFeedback(next);
          if (mounted) setState(() => _all = next);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final book = _book;
    if (!_loaded || book == null) return const Scaffold(body: LoadingBox());
    final property = book.propertyById(widget.id);
    if (property == null) {
      return Scaffold(
        body: EmptyState(
          icon: Icons.search_off_rounded,
          title: tr('prop_not_found'),
          message: tr('prop_may_be_deleted'),
        ),
      );
    }
    final mine = [
      for (final f in _all)
        if (f.propertyId == property.id) f,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final rated = [
      for (final f in mine)
        if (f.rating > 0) f.rating,
    ];
    final average = rated.isEmpty
        ? null
        : rated.fold<int>(0, (t, r) => t + r) / rated.length;
    return Scaffold(
      appBar: AppBar(title: Text(tr('prop_reviews_suggestions'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _record(property),
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('prop_record')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Text(
              average == null
                  ? tr('prop_no_ratings_msg')
                  : rated.length == 1
                      ? trf('prop_avg_rating_one', {'avg': average.toStringAsFixed(1)})
                      : trf('prop_avg_rating_n', {'avg': average.toStringAsFixed(1), 'n': rated.length}),
              style: TextStyle(color: c.ink, height: 1.4),
            ),
          ),
          const SizedBox(height: 12),
          if (mine.isEmpty)
            MonovaCard(
              padding: const EdgeInsets.all(14),
              child: Text(
                tr('prop_nothing_recorded'),
                style: TextStyle(color: c.muted),
              ),
            )
          else
            for (final f in mine)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: MonovaCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              feedbackKindLabel(f.kind),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            dayLabel(f.createdAt),
                            style: TextStyle(color: c.muted, fontSize: 12),
                          ),
                        ],
                      ),
                      Text(
                        '${f.residentName}${f.rating > 0 ? '  ${'★' * f.rating}${'☆' * (5 - f.rating)}' : ''}',
                        style: TextStyle(color: c.muted, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(f.text, style: TextStyle(color: c.ink, height: 1.4)),
                      if (f.ownerReply.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          trf('prop_owner_reply', {'text': f.ownerReply}),
                          style: TextStyle(
                            color: c.muted,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => _reply(f),
                          child: Text(
                            f.ownerReply.isEmpty ? tr('prop_reply') : tr('prop_edit_reply'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _FeedbackForm extends StatefulWidget {
  const _FeedbackForm({
    required this.propertyId,
    required this.existing,
    required this.onSave,
  });

  final String propertyId;
  final List<ResidentFeedback> existing;
  final Future<void> Function(ResidentFeedback) onSave;

  @override
  State<_FeedbackForm> createState() => _FeedbackFormState();
}

class _FeedbackFormState extends State<_FeedbackForm> {
  FeedbackKind _kind = FeedbackKind.review;
  int _rating = 0;
  final _name = TextEditingController();
  final _text = TextEditingController();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final problem = feedbackProblem(
      text: _text.text,
      kind: _kind,
      rating: _rating,
      residentName: _name.text,
    );
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    // The same resident saying the same thing twice on the same day is a duplicate.
    final today = DateTime.now();
    final dup = widget.existing.any(
      (f) =>
          f.propertyId == widget.propertyId &&
          f.kind == _kind &&
          f.residentName.toLowerCase() == _name.text.trim().toLowerCase() &&
          f.text.trim().toLowerCase() == _text.text.trim().toLowerCase() &&
          f.createdAt.year == today.year &&
          f.createdAt.month == today.month &&
          f.createdAt.day == today.day,
    );
    if (dup) {
      setState(() => _error = tr('prop_err_already_today'));
      return;
    }
    await widget.onSave(
      ResidentFeedback(
        id: today.microsecondsSinceEpoch.toString(),
        propertyId: widget.propertyId,
        kind: _kind,
        residentName: _name.text.trim(),
        text: _text.text.trim(),
        rating: _kind == FeedbackKind.review ? _rating : 0,
        createdAt: today,
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<FeedbackKind>(
          initialValue: _kind,
          isExpanded: true,
          decoration: InputDecoration(labelText: tr('prop_type')),
          items: [
            for (final k in FeedbackKind.values)
              DropdownMenuItem(value: k, child: Text(propLabel(feedbackKindLabel(k)))),
          ],
          onChanged: (v) => setState(() => _kind = v ?? _kind),
        ),
        if (_kind == FeedbackKind.review) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  onPressed: () => setState(() => _rating = i),
                  icon: Icon(
                    i <= _rating
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: c.accentStart,
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        TextField(onChanged: (_) => _clearError(), 
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: tr('prop_resident_name_req')),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _text,
          maxLines: 4,
          decoration: InputDecoration(labelText: tr('prop_what_they_said')),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(onPressed: _submit, child: Text(tr('common_save'))),
      ],
    );
  }
}

class _ReplyForm extends StatefulWidget {
  const _ReplyForm({required this.initial, required this.onSave});

  final String initial;
  final Future<void> Function(String) onSave;

  @override
  State<_ReplyForm> createState() => _ReplyFormState();
}

class _ReplyFormState extends State<_ReplyForm> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _text,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: tr('prop_your_reply'),
            helperText: tr('prop_reply_help'),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () async {
            await widget.onSave(_text.text.trim());
            if (context.mounted) Navigator.of(context).pop();
          },
          child: Text(tr('prop_save_reply')),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Hostel complaint QR code

/// One QR code for the whole hostel. Scanning it opens the complaint form, where the resident chooses their room
/// from the list. The code never changes, so it is printed once and stays valid when rooms are added or changed.
class HostelQrSheet extends StatelessWidget {
  const HostelQrSheet({
    super.key,
    required this.property,
    required this.rooms,
    this.hostelCode,
    this.onTurnOn,
    this.onUpdateRooms,
  });

  final Property property;
  final List<HostelRoom> rooms;

  /// Set once QR complaints are turned on. Until then the form offers WhatsApp only.
  final String? hostelCode;

  /// Turns on QR complaints (direct to Monova, as well as WhatsApp) with the current room list.
  final VoidCallback? onTurnOn;

  /// Sends the current room list online. The printed code stays the same.
  final VoidCallback? onUpdateRooms;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final online = hostelCode != null;
    // A code with neither a hostel code nor a WhatsApp number would open "incomplete", so it is not shown.
    final canPrint = online || property.phone.trim().isNotEmpty;
    final link = complaintFormLink(
      CloudConfig.hostingBase,
      code: hostelCode ?? '',
      phone: property.phone,
      hostelName: property.name,
    );
    final roomText = rooms.isEmpty
        ? tr('prop_qr_no_rooms')
        : trf('prop_qr_rooms_list', {'n': rooms.length, 'list': rooms.map((r) => r.number).join(', ')});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          property.name,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        const SizedBox(height: 6),
        Text(
          online
              ? tr('prop_qr_online_msg')
              : tr('prop_qr_offline_msg'),
          style: TextStyle(color: c.muted, height: 1.45),
        ),
        const SizedBox(height: 14),
        if (canPrint)
          Center(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(12),
              child: QrImageView(
                data: link,
                size: 220,
                errorCorrectionLevel: QrErrorCorrectLevel.M,
              ),
            ),
          )
        else
          Text(
            tr('prop_qr_nocode_msg'),
            style: TextStyle(color: c.muted, height: 1.45),
          ),
        const SizedBox(height: 12),
        Text(roomText, style: TextStyle(color: c.muted, fontSize: 12, height: 1.4)),
        const SizedBox(height: 12),
        if (!online && onTurnOn != null)
          OutlinedButton.icon(
            onPressed: onTurnOn,
            icon: const Icon(Icons.cloud_done_rounded, size: 18),
            label: Text(tr('prop_turn_on_direct')),
          ),
        if (online && onUpdateRooms != null)
          OutlinedButton.icon(
            onPressed: onUpdateRooms,
            icon: const Icon(Icons.sync_rounded, size: 18),
            label: Text(tr('prop_update_rooms_online')),
          ),
        const SizedBox(height: 8),
        if (canPrint)
        FilledButton.icon(
          onPressed: () => shareText(
            trf('prop_share_msg', {'name': property.name, 'link': link}),
            subject: trf('prop_share_subject', {'name': property.name}),
          ),
          icon: const Icon(Icons.share_rounded, size: 18),
          label: Text(tr('prop_share_code')),
        ),
      ],
    );
  }
}
