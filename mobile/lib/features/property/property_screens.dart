import 'package:monova_app/core/input_rules.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/complaint_store.dart';
import '../../core/complaints.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/i18n_property.dart';
import '../../core/property_money.dart';
import '../../core/hostel_publish.dart';
import '../../core/property_store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../shared/date_inputs.dart';
import 'map_picker.dart';
import 'onboarding_card.dart';
import 'owner_actions.dart';
import 'property_payments.dart';
import 'property_person.dart';

int _cents(String text) {
  final v = double.tryParse(text.replaceAll(',', '').trim());
  if (v == null || !v.isFinite || v < 0) return 0;
  return (v * 100).round();
}

String _id() => PropertyStore.newId();

bool _validPhone(String s) => s.replaceAll(RegExp(r'\D'), '').length >= 10;

Color _statusColor(MonovaColors c, RoomStatus s) => switch (s) {
  RoomStatus.available => c.income,
  RoomStatus.partiallyOccupied => c.accentStart,
  RoomStatus.fullyOccupied => c.accentEnd,
  RoomStatus.reserved => c.warning,
  RoomStatus.vacatingSoon => c.warning,
  RoomStatus.underMaintenance => c.expense,
  RoomStatus.temporarilyUnavailable => c.muted,
};

/// Loads the book, erasing hotel guest data past the retention period first.
Future<(PropertyBook, int)> _loadBook() async {
  final result = await PropertyStore.loadWithRetention(DateTime.now());
  if (result.$2 > 0) await syncFinance(result.$1);
  return result;
}

/// The list of properties under this owner's account.
class PropertiesScreen extends StatefulWidget {
  const PropertiesScreen({super.key});

  @override
  State<PropertiesScreen> createState() => _PropertiesScreenState();
}

class _PropertiesScreenState extends State<PropertiesScreen> {
  PropertyBook _book = const PropertyBook();
  bool _loaded = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final (book, removed) = await _loadBook();
      if (!mounted) return;
      setState(() {
        _book = book;
        _loaded = true;
      });
      if (removed > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$removed old hotel guest record(s) erased after $guestRetentionDays days.',
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('Properties load failed: $e');
      if (mounted)
        setState(() {
          _error = e;
          _loaded = true;
        });
    }
  }

  Future<void> _addProperty() async {
    final result = await FormSheet.show<Object>(
      context,
      title: tr('prop_add_property'),
      child: const _PropertyForm(),
    );
    if (result is! (Property, bool)) return;
    final (property, direct) = result;
    final next = _book.copyWith(properties: [..._book.properties, property]);
    setState(() => _book = next);
    await PropertyStore.save(next);
    if (!direct || !mounted) return;
    // Turn on direct complaints now. It needs the owner account, so say so if it can't be done yet.
    try {
      await HostelPublish.publish(propertyId: property.id, name: property.name);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('prop_hostel_direct_on')),
          ),
        );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(trf('prop_hostel_direct_later', {'err': '$e'}))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: Text(tr('prop_title_rooms'))),
      // With no property yet, the empty state has its own add button; a floating one would cover its text.
      floatingActionButton: _loaded && _error == null && _book.properties.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: _addProperty,
              icon: const Icon(Icons.add_rounded),
              label: Text(tr('prop_add_property')),
            )
          : null,
      body: !_loaded
          ? const LoadingBox()
          : _error != null
          ? EmptyState(
              icon: Icons.error_outline_rounded,
              title: tr('prop_err_open_props'),
              message: tr('prop_err_nothing_changed'),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                OnboardingCard(book: _book, onAddProperty: _addProperty),
                const SizedBox(height: 12),
                if (_book.properties.isEmpty)
                  EmptyState(
                    icon: Icons.apartment_rounded,
                    title: tr('prop_no_property_title'),
                    message: tr('prop_none_yet_msg'),
                    actionLabel: tr('prop_add_first_property'),
                    onAction: _addProperty,
                  )
                else
                  for (final p in _book.properties) ...[
                    _PropertyTile(
                      property: p,
                      summary: summarizeProperty(p.id, _book, today),
                      onTap: () async {
                        await context.push('/property/${p.id}');
                        await _load();
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
    );
  }
}

class _PropertyTile extends StatelessWidget {
  const _PropertyTile({
    required this.property,
    required this.summary,
    required this.onTap,
  });

  final Property property;
  final PropertySummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return MonovaCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(Icons.apartment_rounded, color: c.accentStart),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  property.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  '${property.category}${property.address.isEmpty ? '' : ' · ${property.address}'}',
                  style: TextStyle(color: c.muted, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  trf('prop_tile_summary', {'rooms': summary.totalRooms, 'free': summary.availableBeds, 'total': summary.totalBeds, 'living': summary.activeTenants}),
                  style: TextStyle(color: c.ink, fontSize: 12),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: c.muted),
        ],
      ),
    );
  }
}

/// One property's dashboard: Room Availability, people, vacancies and recent movements.
class PropertyDashboardScreen extends StatefulWidget {
  const PropertyDashboardScreen({super.key, required this.id});

  final String id;

  @override
  State<PropertyDashboardScreen> createState() =>
      _PropertyDashboardScreenState();
}

class _PropertyDashboardScreenState extends State<PropertyDashboardScreen> {
  PropertyBook _book = const PropertyBook();
  bool _loaded = false;
  Object? _error;
  int? _floor;
  RoomStatus? _status;
  String? _type;
  String _vacancy = 'All rooms';
  String _search = '';

  /// The summary tile whose filter is on, so the room list can say what it is showing.
  String? _quick;

  /// Every complaint on this phone, used to mark rooms that have an open one.
  List<Complaint> _complaints = const [];

  /// Tapping a summary tile sets the filter that matches it. Tiles without a room filter show every room.
  void _applyTile(String tile) {
    setState(() {
      _floor = null;
      _status = null;
      _type = null;
      _vacancy = 'All rooms';
      _quick = tile;
      switch (tile) {
        case 'Available rooms':
          _status = RoomStatus.available;
        case 'Partially occupied':
          _status = RoomStatus.partiallyOccupied;
        case 'Reserved rooms':
          _status = RoomStatus.reserved;
        case 'Occupied rooms':
          _vacancy = 'Occupied rooms';
        case 'Under maintenance':
          _vacancy = 'Under maintenance';
        case 'Available beds':
          _vacancy = 'Rooms with vacant beds';
        default:
          _quick = null;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final (book, _) = await _loadBook();
      final complaints = await ComplaintStore.loadComplaints();
      if (mounted)
        setState(() {
          _book = book;
          _complaints = complaints;
          _loaded = true;
        });
    } catch (e) {
      debugPrint('Property load failed: $e');
      if (mounted)
        setState(() {
          _error = e;
          _loaded = true;
        });
    }
  }

  Future<void> _apply(PropertyBook next) async {
    setState(() => _book = next);
    try {
      await PropertyStore.save(next);
      await syncFinance(next);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('prop_save_fail')),
          ),
        );
    }
  }

  Future<void> _editProperty(Property p) async {
    final result = await FormSheet.show<Property>(
      context,
      title: tr('prop_edit_property'),
      child: _PropertyForm(initial: p),
    );
    if (result == null) return;
    await _apply(
      _book.copyWith(
        properties: [
          for (final x in _book.properties) x.id == p.id ? result : x,
        ],
      ),
    );
  }

  Future<void> _deleteProperty(Property p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trf('prop_delete_name_q', {'name': p.name})),
        content: Text(
          tr('prop_delete_prop_body'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('common_cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.monova.expense,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('common_delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _apply(deleteProperty(_book, p.id));
    if (mounted) context.go('/property');
  }

  Future<void> _addRoom(Property p) async {
    final existing = _book
        .roomsOf(p.id)
        .map((r) => r.number.toLowerCase())
        .toSet();
    final result = await FormSheet.show<Room>(
      context,
      title: tr('prop_add_room'),
      child: _RoomForm(
        propertyId: p.id,
        existingNumbers: existing,
        propertyFloors: p.floors,
      ),
    );
    if (result == null) return;
    await _apply(_book.copyWith(rooms: [..._book.rooms, result]));
  }

  Future<void> _addPerson(Property p) async {
    final person = await addPersonFlow(context, _book, p.id);
    if (person == null) return;
    await _apply(withPerson(_book, person));
  }

  Future<void> _editRoomHere(Room room) async {
    final next = await editRoomFlow(context, _book, room);
    if (next != null) await _apply(next);
  }

  Future<void> _deleteRoomHere(Room room) async {
    final next = await deleteRoomFlow(context, _book, room);
    if (next != null) await _apply(next);
  }

  Future<void> _toggleMaintenanceHere(Room room) async {
    await _apply(
      _book.copyWith(
        rooms: [
          for (final r in _book.rooms)
            r.id == room.id ? r.copyWith(maintenance: !room.maintenance) : r,
        ],
      ),
    );
  }

  Future<void> _openRoom(Room room) async {
    await FormSheet.show<void>(
      context,
      title: trf('prop_room_n', {'n': room.number}),
      child: _RoomDetail(roomId: room.id, book: _book, onChanged: _apply),
    );
    await _load();
  }

  bool _matches(RoomSnapshot s) {
    if (_floor != null && s.room.floor != _floor) return false;
    if (_status != null && s.status != _status) return false;
    if (_type != null && s.room.type != _type) return false;
    // Vacancy is checked separately from status, because a shared room can have vacant beds and still be occupied.
    switch (_vacancy) {
      case 'Vacant rooms':
        if (s.hasOccupants || s.room.maintenance || s.room.unavailable)
          return false;
      case 'Rooms with vacant beds':
        if (s.availableBeds <= 0) return false;
      case 'Occupied rooms':
        if (!s.hasOccupants) return false;
      case 'Fully occupied':
        if (s.status != RoomStatus.fullyOccupied) return false;
      case 'Reserved':
        if (s.status != RoomStatus.reserved) return false;
      case 'Under maintenance':
        if (!s.room.maintenance) return false;
    }
    if (_search.trim().isNotEmpty &&
        !s.room.number.toLowerCase().contains(_search.trim().toLowerCase()))
      return false;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    if (!_loaded) return const Scaffold(body: LoadingBox());
    final property = _book.propertyById(widget.id);
    if (_error != null || property == null) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('prop_property'))),
        body: EmptyState(
          icon: Icons.error_outline_rounded,
          title: _error != null
              ? tr('prop_err_open_this')
              : tr('prop_not_found'),
          message: tr('prop_deleted_choose'),
        ),
      );
    }

    final today = DateTime.now();
    final summary = summarizeProperty(property.id, _book, today);
    // Rooms with an open complaint, counted by room number, so they can be shown in red.
    final openByRoom = <String, int>{};
    for (final x in _complaints) {
      if (x.propertyId == property.id && x.isOpen)
        openByRoom[x.roomNumber] = (openByRoom[x.roomNumber] ?? 0) + 1;
    }
    final openComplaintCount = _complaints
        .where((x) => x.propertyId == property.id && x.isOpen)
        .length;
    final people = [
      for (final p in _book.persons)
        if (p.propertyId == property.id) p,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final stays = [
      for (final t in _book.tenancies)
        if (t.propertyId == property.id) t,
    ];
    final vacated = stays.where((t) => t.vacated).toList()
      ..sort((a, b) => b.actualCheckout!.compareTo(a.actualCheckout!));
    final arrivals = [
      for (final t in stays)
        if (!t.checkIn.isAfter(today)) t,
    ]..sort((a, b) => b.checkIn.compareTo(a.checkIn));

    Widget heroFigure(String label, String value) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: c.onAccent,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: c.onAccent.withValues(alpha: 0.9),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        );

    Widget filterChip(String label, int count, String tile) => FilterChip(
          label: Text('$label · $count'),
          selected: _quick == tile,
          onSelected: (_) => _applyTile(tile),
        );

    Widget roomsTab() => ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          children: [
            MonovaCard(
              gradient: c.hero,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  heroFigure(tr('prop_tab_rooms'), '${summary.totalRooms}'),
                  heroFigure(tr('prop_f_beds_free'), trf('prop_free_of_total', {'free': summary.availableBeds, 'total': summary.totalBeds})),
                  heroFigure(tr('prop_living_here'), '${summary.activeTenants}'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                filterChip(tr('prop_f_available'), summary.availableRooms, 'Available rooms'),
                filterChip(tr('prop_f_occupied'), summary.occupiedRooms, 'Occupied rooms'),
                filterChip(tr('prop_f_partly'), summary.partiallyOccupiedRooms, 'Partially occupied'),
                filterChip(tr('prop_f_reserved'), summary.reservedRooms, 'Reserved rooms'),
                filterChip(tr('prop_f_maint'), summary.maintenanceRooms, 'Under maintenance'),
                filterChip(tr('prop_f_beds_free'), summary.availableBeds, 'Available beds'),
                if (_quick != null)
                  ActionChip(label: Text(tr('prop_show_all_rooms')), onPressed: () => _applyTile('Total rooms')),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _addRoom(property),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(tr('prop_add_room_short')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/property/${property.id}/complaints'),
                    icon: const Icon(Icons.report_outlined),
                    label: Text(openComplaintCount > 0 ? trf('prop_complaints_n', {'n': openComplaintCount}) : tr('prop_complaints')),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (summary.rooms.isEmpty)
              EmptyState(
                icon: Icons.meeting_room_outlined,
                title: tr('prop_no_rooms_yet'),
                message: tr('prop_no_rooms_msg'),
                actionLabel: tr('prop_add_room'),
                onAction: () => _addRoom(property),
              )
            else
              _VacancyBoard(
                rooms: summary.rooms,
                openByRoom: openByRoom,
                onOpen: (room) => _openRoom(room),
              ),
            const SizedBox(height: 14),
            if (property.hasLocation) ...[
              PropertyLocationRow(property: property),
              const SizedBox(height: 10),
            ],
            if (!property.hasLocation && property.address.isNotEmpty)
              Text(property.address, style: TextStyle(color: c.muted, fontSize: 12)),
          ],
        );

    Widget peopleTab() => ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          children: [
            SectionTitle(
              tr('prop_tab_people'),
              action: tr('prop_add_person'),
              onAction: () => _addPerson(property),
            ),
            const SizedBox(height: 8),
            if (people.isEmpty)
              MonovaCard(
                child: Text(
                  tr('prop_no_people_msg'),
                  style: TextStyle(color: c.muted),
                ),
              )
            else
              for (final p in people) ...[
                MonovaCard(
                  padding: const EdgeInsets.all(12),
                  onTap: () => context.push('/person/${p.id}'),
                  child: Row(
                    children: [
                      Icon(Icons.person_outline_rounded, color: c.accentStart),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text('${p.role} · ${p.phone}', style: TextStyle(color: c.muted, fontSize: 12)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: c.muted),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            const SizedBox(height: 18),
            SectionTitle(tr('prop_upcoming_vacancies')),
            const SizedBox(height: 8),
            if (summary.upcomingVacancies.isEmpty)
              MonovaCard(
                child: Text(
                  trf('prop_nobody_leaving', {'days': vacancyWindowDays}),
                  style: TextStyle(color: c.muted),
                ),
              )
            else
              for (final t in summary.upcomingVacancies) ...[
                _StayTile(
                  stay: t,
                  room: _book.roomById(t.roomId),
                  line: t.expectedCheckout == null
                      ? tr('prop_no_expected_checkout')
                      : trf('prop_expected_leave', {'date': dayLabel(t.expectedCheckout!)}),
                ),
                const SizedBox(height: 8),
              ],
          ],
        );

    Widget moneyTab() => ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          children: [
            MoneyThisMonth(book: _book, propertyId: property.id),
            const SizedBox(height: 14),
            PaymentsSection(
              book: _book,
              payments: paymentsOf(_book, property.id),
              onChanged: _apply,
              propertyId: property.id,
              title: tr('prop_tx_and_expenses'),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () => showBillSplit(context, _book, property),
              icon: const Icon(Icons.call_split_rounded),
              label: Text(tr('prop_split_bill')),
            ),
          ],
        );

    Widget historyTab() => ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          children: [
            if (property.retainsGuestData) ...[
              MonovaCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.shield_outlined, color: c.accentStart),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        trf('prop_guest_erase_note', {'days': guestRetentionDays}),
                        style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            SectionTitle(tr('prop_recently_vacated')),
            const SizedBox(height: 8),
            if (vacated.isEmpty)
              MonovaCard(child: Text(tr('prop_no_checkouts'), style: TextStyle(color: c.muted)))
            else
              for (final t in vacated.take(5)) ...[
                _StayTile(
                  stay: t,
                  room: _book.roomById(t.roomId),
                  line: trf('prop_left_on', {'date': dayLabel(t.actualCheckout!)}),
                ),
                const SizedBox(height: 8),
              ],
            const SizedBox(height: 18),
            SectionTitle(tr('prop_recent_checkins')),
            const SizedBox(height: 8),
            if (arrivals.isEmpty)
              MonovaCard(child: Text(tr('prop_no_checkins'), style: TextStyle(color: c.muted)))
            else
              for (final t in arrivals.take(5)) ...[
                _StayTile(
                  stay: t,
                  room: _book.roomById(t.roomId),
                  line: trf('prop_checked_in_on', {'date': dayLabel(t.checkIn)}),
                ),
                const SizedBox(height: 8),
              ],
          ],
        );

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(property.name),
          actions: [
            IconButton(
              tooltip: tr('prop_tip_hub'),
              icon: const Icon(Icons.dashboard_customize_outlined),
              onPressed: () => context.push('/property/${property.id}/hub'),
            ),
            IconButton(
              tooltip: tr('prop_edit_property'),
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _editProperty(property),
            ),
            PopupMenuButton<String>(
              tooltip: tr('prop_tip_more'),
              onSelected: (v) {
                if (v == 'delete') _deleteProperty(property);
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'delete', child: Text(tr('prop_delete_property'))),
              ],
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: tr('prop_tab_rooms')),
              Tab(text: tr('prop_tab_people')),
              Tab(text: tr('prop_tab_money')),
              Tab(text: tr('prop_history')),
            ],
          ),
        ),
        body: TabBarView(
          children: [roomsTab(), peopleTab(), moneyTab(), historyTab()],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    this.onHero = false,
    this.selected = false,
    this.alert = false,
    this.onTap,
  });

  final String label;
  final String value;
  final bool onHero;

  /// Solid red tile, used for complaints that still need action.
  final bool alert;

  /// Outlines the tile while its filter is on.
  final bool selected;

  /// Tapping the tile filters the room list to match it. Null when the tile has no room filter.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final fg = alert ? Colors.white : (onHero ? c.onAccent : c.ink);
    final tile = Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: alert
            ? c.expense
            : (onHero ? c.onAccent.withValues(alpha: 0.14) : c.raised),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? c.onAccent : Colors.transparent,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              color: fg,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: onHero ? c.onAccent.withValues(alpha: 0.9) : c.muted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return tile;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: tile,
      ),
    );
  }
}

class _FilterBox<T> extends StatelessWidget {
  const _FilterBox({
    required this.label,
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onChanged,
  });

  final String label;
  final T? value;
  final List<T> items;
  final String Function(T) labelOf;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      child: DropdownButtonFormField<T?>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          DropdownMenuItem<T?>(value: null, child: Text(tr('prop_all'))),
          for (final i in items)
            DropdownMenuItem<T?>(
              value: i,
              child: Text(labelOf(i), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }
}

/// Edits a room: its number, floor, sharing, rent and type. Returns the updated book, or null when cancelled or refused.
/// Changing a whole-room rental to per-bed moves the people in it to beds, when they fit.
Future<PropertyBook?> editRoomFlow(
  BuildContext context,
  PropertyBook book,
  Room room,
) async {
  final others = {
    for (final r in book.roomsOf(room.propertyId))
      if (r.id != room.id) r.number.toLowerCase(),
  };
  final updated = await FormSheet.show<Room>(
    context,
    title: trf('prop_edit_room_n', {'n': room.number}),
    child: _RoomForm(
      propertyId: room.propertyId,
      existingNumbers: others,
      propertyFloors: book.propertyById(room.propertyId)?.floors ?? 1,
      initial: room,
    ),
  );
  if (updated == null) return null;
  final withRoom = book.copyWith(
    rooms: [for (final r in book.rooms) r.id == room.id ? updated : r],
  );
  final (moved, problem) = moveWholeRoomStays(withRoom, updated);
  if (problem != null) {
    if (context.mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(problem)));
    return null;
  }
  return moved;
}

/// Deletes a room (it is hidden and its history kept), after checking nobody is in it or booked.
Future<PropertyBook?> deleteRoomFlow(
  BuildContext context,
  PropertyBook book,
  Room room,
) async {
  final problem = roomDeletionProblem(book, room.id, DateTime.now());
  if (problem != null) {
    if (context.mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(problem)));
    return null;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(trf('prop_delete_room_q', {'n': room.number})),
      content: Text(
        tr('prop_delete_room_body'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(tr('common_cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: context.monova.expense,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(tr('common_delete')),
        ),
      ],
    ),
  );
  if (ok != true) return null;
  return book.copyWith(
    rooms: [
      for (final r in book.rooms)
        r.id == room.id ? room.copyWith(archived: true) : r,
    ],
  );
}

class _RoomTile extends StatelessWidget {
  const _RoomTile({
    required this.snapshot,
    required this.onTap,
    this.openComplaints = 0,
    this.onEdit,
    this.onMaintenance,
    this.onDelete,
  });

  final RoomSnapshot snapshot;
  final VoidCallback onTap;

  /// Open complaints for this room. Any number above zero shows the room in red.
  final int openComplaints;
  final VoidCallback? onEdit;
  final VoidCallback? onMaintenance;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final room = snapshot.room;
    final color = openComplaints > 0
        ? c.expense
        : _statusColor(c, snapshot.status);
    final bedLine = room.wholeRoomRental
        ? (snapshot.hasOccupants ? tr('prop_whole_let') : tr('prop_whole_free'))
        : trf('prop_beds_free_sharing', {'free': snapshot.availableBeds, 'total': room.beds, 'sharing': room.beds});
    final names = [for (final t in snapshot.occupants) t.name].join(', ');
    return MonovaCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      child: Row(
        children: [
          Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              room.number,
              textAlign: TextAlign.center,
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${floorLabel(room.floor)} · ${propLabel(room.type)}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(bedLine, style: TextStyle(color: c.muted, fontSize: 12)),
                if (names.isNotEmpty)
                  Text(
                    names,
                    style: TextStyle(color: c.muted, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                if (openComplaints > 0)
                  Text(
                    openComplaints == 1 ? tr('prop_open_complaint_one') : trf('prop_open_complaints_n', {'n': openComplaints}),
                    style: TextStyle(
                      color: c.expense,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              propLabel(roomStatusLabel(snapshot.status)),
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: tr('prop_room_options'),
            icon: Icon(Icons.more_vert_rounded, color: c.muted),
            onSelected: (v) {
              switch (v) {
                case 'edit':
                  onEdit?.call();
                case 'maintenance':
                  onMaintenance?.call();
                case 'delete':
                  onDelete?.call();
              }
            },
            itemBuilder: (_) => [
              if (onEdit != null)
                PopupMenuItem(value: 'edit', child: Text(tr('prop_edit_room'))),
              if (onMaintenance != null)
                PopupMenuItem(
                  value: 'maintenance',
                  child: Text(
                    room.maintenance
                        ? tr('prop_finish_maint')
                        : tr('prop_mark_maint'),
                  ),
                ),
              if (onDelete != null)
                PopupMenuItem(
                  value: 'delete',
                  child: Text(tr('prop_delete_room')),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Vacancy on the dashboard: a sharing filter and a vacancy filter at the top, then one tile per room.
/// A tile shows the room's free beds and status, is red while it has an open complaint, and opens the room.
class _VacancyBoard extends StatefulWidget {
  const _VacancyBoard({
    required this.rooms,
    required this.openByRoom,
    required this.onOpen,
  });

  final List<RoomSnapshot> rooms;
  final Map<String, int> openByRoom;
  final void Function(Room room) onOpen;

  @override
  State<_VacancyBoard> createState() => _VacancyBoardState();
}

class _VacancyBoardState extends State<_VacancyBoard> {
  /// Beds in the room (1 sharing, 2 sharing...). Null means all.
  int? _sharing;

  /// all, bed (has a vacant bed), full (no bed free), empty (no one in the room).
  String _vacancy = 'all';

  bool _match(RoomSnapshot s) {
    if (_sharing != null && s.room.beds != _sharing) return false;
    switch (_vacancy) {
      case 'bed':
        return s.availableBeds > 0;
      case 'full':
        return s.availableBeds == 0;
      case 'empty':
        return !s.hasOccupants;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final sharings = {for (final s in widget.rooms) s.room.beds}.toList()
      ..sort();
    final shown =
        [
          for (final s in widget.rooms)
            if (_match(s)) s,
        ]..sort(
          (a, b) => a.room.floor != b.room.floor
              ? a.room.floor.compareTo(b.room.floor)
              : a.room.number.compareTo(b.room.number),
        );
    final label = TextStyle(
      color: c.muted,
      fontSize: 12,
      fontWeight: FontWeight.w700,
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.glassFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('prop_sharing'), style: label),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text(tr('prop_all')),
                selected: _sharing == null,
                onSelected: (_) => setState(() => _sharing = null),
              ),
              for (final n in sharings)
                ChoiceChip(
                  label: Text(n == 1 ? '1 sharing' : '$n sharing'),
                  selected: _sharing == n,
                  onSelected: (_) => setState(() => _sharing = n),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(tr('prop_vacancy'), style: label),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text(tr('prop_all_rooms')),
                selected: _vacancy == 'all',
                onSelected: (_) => setState(() => _vacancy = 'all'),
              ),
              ChoiceChip(
                label: Text(tr('prop_vacant_beds')),
                selected: _vacancy == 'bed',
                onSelected: (_) => setState(() => _vacancy = 'bed'),
              ),
              ChoiceChip(
                label: Text(tr('prop_full')),
                selected: _vacancy == 'full',
                onSelected: (_) => setState(() => _vacancy = 'full'),
              ),
              ChoiceChip(
                label: Text(tr('prop_whole_free')),
                selected: _vacancy == 'empty',
                onSelected: (_) => setState(() => _vacancy = 'empty'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            trf('prop_showing', {'shown': shown.length, 'total': widget.rooms.length}),
            style: TextStyle(
              color: c.muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (shown.isEmpty)
            Text(
              tr('prop_no_room_match'),
              style: TextStyle(color: c.muted),
            )
          else
            EqualTileGrid(
              minTileWidth: 160,
              tileHeight: 104,
              children: [
                for (final s in shown)
                  _RoomBedTile(
                    snapshot: s,
                    open: widget.openByRoom[s.room.number] ?? 0,
                    onTap: () => widget.onOpen(s.room),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _RoomBedTile extends StatelessWidget {
  const _RoomBedTile({
    required this.snapshot,
    required this.open,
    required this.onTap,
  });

  final RoomSnapshot snapshot;
  final int open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final room = snapshot.room;
    final free =
        snapshot.availableBeds > 0 ||
        (room.wholeRoomRental && !snapshot.hasOccupants);
    final beds = room.wholeRoomRental
        ? (snapshot.hasOccupants ? tr('prop_whole_let') : tr('prop_whole_free'))
        : trf('prop_beds_free_of', {'free': snapshot.availableBeds, 'total': room.beds});
    return Material(
      color: c.glassFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: open > 0 ? c.expense : c.border,
          width: open > 0 ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      trf('prop_room_n', {'n': room.number}),
                      style: TextStyle(
                        color: c.ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  if (open > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: c.expense,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        trf('prop_open_badge', {'n': open}),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                trf('prop_floor_sharing', {'floor': floorLabel(room.floor), 'n': room.beds}),
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
              const Spacer(),
              Text(
                beds,
                style: TextStyle(
                  color: free ? c.income : c.muted,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              Text(
                propLabel(roomStatusLabel(snapshot.status)),
                style: TextStyle(color: c.muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StayTile extends StatelessWidget {
  const _StayTile({required this.stay, required this.room, required this.line});

  final Tenancy stay;
  final Room? room;
  final String line;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return MonovaCard(
      padding: const EdgeInsets.all(14),
      onTap: stay.personId.isEmpty
          ? null
          : () => context.push('/person/${stay.personId}'),
      child: Row(
        children: [
          Icon(Icons.person_outline_rounded, color: c.accentStart),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stay.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  '${room == null ? tr('prop_room_deleted') : stay.wholeRoom ? trf('prop_room_n', {'n': room!.number}) : trf('prop_room_bed', {'n': room!.number, 'b': stay.bed})} · $line',
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          if (stay.vacatingSoon)
            Text(
              tr('prop_vacating_soon'),
              style: TextStyle(
                color: c.warning,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

/// The room sheet: every bed (or the whole room) with who is in it, add person, check out, edit and delete.
class _RoomDetail extends StatefulWidget {
  const _RoomDetail({
    required this.roomId,
    required this.book,
    required this.onChanged,
  });

  final String roomId;
  final PropertyBook book;
  final ValueChanged<PropertyBook> onChanged;

  @override
  State<_RoomDetail> createState() => _RoomDetailState();
}

class _RoomDetailState extends State<_RoomDetail> {
  late PropertyBook _book = widget.book;

  void _set(PropertyBook next) {
    setState(() => _book = next);
    widget.onChanged(next);
  }

  Future<void> _addToBed(Room room, int bed) async {
    final person = await addPersonFlow(context, _book, room.propertyId);
    if (person == null || !mounted) return;
    final withPerson0 = withPerson(_book, person);
    final stay = await FormSheet.show<Tenancy>(
      context,
      title: trf('prop_checkin_name', {'name': person.name}),
      child: _CheckInForm(
        room: room,
        tenancies: withPerson0.tenancies,
        person: person,
        initialBed: bed,
      ),
    );
    if (stay == null) return;
    _set(withPerson0.copyWith(tenancies: [...withPerson0.tenancies, stay]));
  }

  Future<void> _checkOut(Tenancy stay) async {
    final result = await FormSheet.show<Tenancy>(
      context,
      title: trf('prop_checkout_name', {'name': stay.name}),
      child: _CheckOutForm(stay: stay),
    );
    if (result == null) return;
    _set(
      _book.copyWith(
        tenancies: [
          for (final t in _book.tenancies) t.id == stay.id ? result : t,
        ],
      ),
    );
  }

  void _toggleVacating(Tenancy stay) {
    _set(
      _book.copyWith(
        tenancies: [
          for (final t in _book.tenancies)
            t.id == stay.id ? t.copyWith(vacatingSoon: !t.vacatingSoon) : t,
        ],
      ),
    );
  }

  void _setRoom(Room room, {bool? maintenance, bool? unavailable}) {
    final updated = room.copyWith(
      maintenance: maintenance,
      unavailable: unavailable,
    );
    _set(
      _book.copyWith(
        rooms: [for (final r in _book.rooms) r.id == room.id ? updated : r],
      ),
    );
  }

  Future<void> _editRoom(Room room) async {
    final next = await editRoomFlow(context, _book, room);
    if (next != null) _set(next);
  }

  Future<void> _deleteRoom(Room room) async {
    final next = await deleteRoomFlow(context, _book, room);
    if (next == null) return;
    _set(next);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final room = _book.roomById(widget.roomId);
    if (room == null || room.archived) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(tr('prop_room_deleted_msg')),
      );
    }
    final snap = snapshotRoom(room, _book.tenancies, DateTime.now());
    final statusColor = _statusColor(c, snap.status);

    Widget slot(String label, Tenancy? stay, int bed) {
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.raised,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: stay == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: TextStyle(color: c.muted, fontSize: 12),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tr('prop_free'),
                          style: TextStyle(
                            color: c.income,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    )
                  : InkWell(
                      onTap: stay.personId.isEmpty
                          ? null
                          : () => context.push('/person/${stay.personId}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: TextStyle(color: c.muted, fontSize: 12),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            stay.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${trf('prop_since_date', {'date': dayLabel(stay.checkIn)})}${stay.expectedCheckout == null ? '' : ' · ${trf('prop_leaves_date', {'date': dayLabel(stay.expectedCheckout!)})}'}',
                            style: TextStyle(color: c.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
            ),
            if (stay == null)
              FilledButton.tonal(
                onPressed: () => _addToBed(room, bed),
                child: Text(tr('prop_add_person')),
              )
            else ...[
              IconButton(
                tooltip: stay.vacatingSoon
                    ? tr('prop_clear_vacating')
                    : tr('prop_mark_vacating'),
                icon: Icon(
                  stay.vacatingSoon ? Icons.flag_rounded : Icons.flag_outlined,
                  color: c.warning,
                ),
                onPressed: () => _toggleVacating(stay),
              ),
              FilledButton.tonal(
                onPressed: () => _checkOut(stay),
                child: Text(tr('prop_check_out')),
              ),
            ],
          ],
        ),
      );
    }

    final rows = <Widget>[];
    if (room.wholeRoomRental) {
      Tenancy? whole;
      for (final t in snap.occupants) {
        if (t.wholeRoom) whole = t;
      }
      rows.add(slot(tr('prop_whole_room'), whole, 0));
    } else {
      final occupantOf = {for (final t in snap.occupants) t.bed: t};
      for (var b = 1; b <= room.beds; b++) {
        rows.add(slot(trf('prop_bed_of',{'b': b, 'n': room.beds}), occupantOf[b], b));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                propLabel(roomStatusLabel(snap.status)),
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${floorLabel(room.floor)} · ${propLabel(room.type)} · ${room.wholeRoomRental ? tr('prop_rented_whole') : trf('prop_rented_per_bed',{'n': room.beds})}',
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ...rows,
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('prop_under_maint')),
          subtitle: Text(tr('prop_maint_sub')),
          value: room.maintenance,
          onChanged: (v) => _setRoom(room, maintenance: v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('prop_temp_unavail')),
          subtitle: Text(
            tr('prop_temp_unavail_sub'),
          ),
          value: room.unavailable,
          onChanged: (v) => _setRoom(room, unavailable: v),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _editRoom(room),
                icon: const Icon(Icons.edit_outlined),
                label: Text(tr('prop_edit_room')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _deleteRoom(room),
                icon: Icon(Icons.delete_outline_rounded, color: c.expense),
                label: Text(tr('prop_delete_room'), style: TextStyle(color: c.expense)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Allocates a person to a bed (or the whole room) for a stay: dates, rent, advance and deposit.
class _CheckInForm extends StatefulWidget {
  const _CheckInForm({
    required this.room,
    required this.tenancies,
    required this.person,
    required this.initialBed,
  });

  final Room room;
  final List<Tenancy> tenancies;
  final Person person;
  final int initialBed;

  @override
  State<_CheckInForm> createState() => _CheckInFormState();
}

class _CheckInFormState extends State<_CheckInForm> {
  final _rent = TextEditingController();
  final _deposit = TextEditingController();
  final _advance = TextEditingController();
  final _notes = TextEditingController();
  late int _bed = widget.initialBed < 1 ? 1 : widget.initialBed;
  DateTime _checkIn = DateTime.now();
  bool _useExpected = false;
  DateTime _expected = DateTime.now().add(const Duration(days: 30));
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.room.rentCents > 0)
      _rent.text = (widget.room.rentCents / 100).toStringAsFixed(0);
  }

  @override
  void dispose() {
    _rent.dispose();
    _deposit.dispose();
    _advance.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final bed = widget.room.wholeRoomRental ? 0 : _bed;
    final expected = _useExpected ? _expected : null;
    final problem = checkInProblem(
      room: widget.room,
      tenancies: widget.tenancies,
      bed: bed,
      name: widget.person.name,
      checkIn: _checkIn,
      expectedCheckout: expected,
    );
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.of(context).pop(
      Tenancy(
        id: _id(),
        propertyId: widget.room.propertyId,
        roomId: widget.room.id,
        bed: bed,
        personId: widget.person.id,
        name: widget.person.name,
        phone: widget.person.phone,
        checkIn: dayOnly(_checkIn),
        expectedCheckout: expected == null ? null : dayOnly(expected),
        rentCents: _cents(_rent.text),
        depositCents: _cents(_deposit.text),
        advanceCents: _cents(_advance.text),
        notes: _notes.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final room = widget.room;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonovaCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(Icons.person_outline_rounded, color: c.accentStart),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${widget.person.name} · ${widget.person.phone}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (!room.wholeRoomRental)
          DropdownButtonFormField<int>(
            initialValue: _bed,
            decoration: InputDecoration(labelText: tr('prop_bed')),
            items: [
              for (var b = 1; b <= room.beds; b++)
                DropdownMenuItem(value: b, child: Text(trf('prop_bed_n', {'n': b}))),
            ],
            onChanged: (v) => setState(() => _bed = v ?? _bed),
          ),
        if (!room.wholeRoomRental) const SizedBox(height: 12),
        DateSelector(
          label: tr('prop_checkin_date'),
          value: _checkIn,
          firstYear: 2020,
          onChanged: (d) => setState(() => _checkIn = d),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('prop_set_expected')),
          value: _useExpected,
          onChanged: (v) => setState(() => _useExpected = v),
        ),
        if (_useExpected)
          DateSelector(
            label: tr('prop_expected_checkout'),
            value: _expected,
            firstYear: 2020,
            onChanged: (d) => setState(() => _expected = d),
          ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _rent,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: amountFormatters,
          decoration: InputDecoration(
            labelText: trf('prop_rent_billing',{'billing': propLabel(room.billing).toLowerCase()}),
            prefixText: '₹ ',
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(onChanged: (_) => _clearError(), 
                controller: _advance,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: amountFormatters,
                decoration: InputDecoration(
                  labelText: tr('prop_advance_paid'),
                  prefixText: '₹ ',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(onChanged: (_) => _clearError(), 
                controller: _deposit,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: amountFormatters,
                decoration: InputDecoration(
                  labelText: tr('prop_deposit'),
                  prefixText: '₹ ',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _notes,
          decoration: InputDecoration(labelText: tr('prop_notes_opt')),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(tr('prop_confirm_alloc'))),
      ],
    );
  }
}

class _CheckOutForm extends StatefulWidget {
  const _CheckOutForm({required this.stay});

  final Tenancy stay;

  @override
  State<_CheckOutForm> createState() => _CheckOutFormState();
}

class _CheckOutFormState extends State<_CheckOutForm> {
  final _deduction = TextEditingController(text: '0');
  final _reason = TextEditingController();
  DateTime _on = DateTime.now();
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _deduction.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    try {
      final updated = checkOutTenancy(
        widget.stay,
        _on,
        deductionCents: _cents(_deduction.text),
        reason: _reason.text.trim(),
      );
      Navigator.of(context).pop(updated);
    } on ArgumentError catch (e) {
      setState(() => _error = e.message.toString());
    } on StateError catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final stay = widget.stay;
    final refund = stay.depositCents - _cents(_deduction.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonovaCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                trf('prop_checked_in_on', {'date': dayLabel(stay.checkIn)}),
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text('${tr('prop_pay_deposit_received')}: ${money(stay.depositCents / 100)}'),
              Text('${tr('prop_pay_advance_received')}: ${money(stay.advanceCents / 100)}'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        DateSelector(
          label: tr('prop_checkout_date'),
          value: _on,
          firstYear: 2020,
          onChanged: (d) => setState(() => _on = d),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _deduction,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: amountFormatters,
          decoration: InputDecoration(
            labelText: tr('prop_deduction'),
            prefixText: '₹ ',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _reason,
          decoration: InputDecoration(
            labelText: tr('prop_deduction_reason'),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          refund >= 0
              ? trf('prop_refund_to', {'name': stay.name, 'amt': money(refund / 100)})
              : trf('prop_still_owes', {'name': stay.name, 'amt': money(-refund / 100)}),
          style: TextStyle(
            color: refund >= 0 ? c.income : c.expense,
            fontWeight: FontWeight.w700,
          ),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(onPressed: _save, child: Text(tr('prop_confirm_checkout'))),
      ],
    );
  }
}

/// Adds or edits a room. Sharing is the number of beds: pick 1 to 6, or 7 or more and type the number.
class _RoomForm extends StatefulWidget {
  const _RoomForm({
    required this.propertyId,
    required this.existingNumbers,
    required this.propertyFloors,
    this.initial,
  });

  /// The total floors registered for the property. The floor dropdown offers only these.
  final int propertyFloors;

  final String propertyId;
  final Set<String> existingNumbers;
  final Room? initial;

  @override
  State<_RoomForm> createState() => _RoomFormState();
}

class _RoomFormState extends State<_RoomForm> {
  late final _number = TextEditingController(
    text: widget.initial?.number ?? '',
  );
  late int _floorValue = widget.initial?.floor ?? 0;
  late final _moreCtrl = TextEditingController(
    text: (widget.initial?.beds ?? 0) > 6 ? '${widget.initial!.beds}' : '7',
  );
  late final _rent = TextEditingController(
    text: (widget.initial?.rentCents ?? 0) > 0
        ? (widget.initial!.rentCents / 100).toStringAsFixed(0)
        : '',
  );
  late final _amenities = TextEditingController(
    text: widget.initial?.amenities ?? '',
  );
  late final _notes = TextEditingController(text: widget.initial?.notes ?? '');
  late int _beds = widget.initial?.beds ?? 1;
  late bool _more = (widget.initial?.beds ?? 1) > 6;
  late bool _whole = widget.initial?.wholeRoomRental ?? false;
  late String _billing = widget.initial?.billing ?? billingTypes.first;
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    for (final c in [_number, _moreCtrl, _rent, _amenities, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final number = _number.text.trim();
    final floor = _floorValue;
    final beds = _beds;
    if (number.isEmpty) {
      setState(() => _error = tr('prop_err_room_no'));
      return;
    }
    if (widget.existingNumbers.contains(number.toLowerCase())) {
      setState(() => _error = trf('prop_err_room_exists',{'n': number}));
      return;
    }
    if (floor < -5 || floor > 200) {
      setState(
        () => _error = tr('prop_err_floor'),
      );
      return;
    }
    if (_more && beds < 7) {
      setState(() => _error = tr('prop_err_seven'));
      return;
    }
    if (beds < 1 || beds > 200) {
      setState(() => _error = tr('prop_err_people_range'));
      return;
    }
    final base = widget.initial;
    Navigator.of(context).pop(
      Room(
        id: base?.id ?? _id(),
        propertyId: widget.propertyId,
        number: number,
        floor: floor,
        type: _whole ? 'Entire room' : sharingLabel(beds),
        beds: beds,
        wholeRoomRental: _whole,
        rentCents: _cents(_rent.text),
        billing: _billing,
        maintenance: base?.maintenance ?? false,
        unavailable: base?.unavailable ?? false,
        archived: false,
        amenities: _amenities.text.trim(),
        notes: _notes.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(onChanged: (_) => _clearError(), 
          controller: _number,
          autofocus: widget.initial == null,
          decoration: InputDecoration(
            labelText: tr('prop_room_number_label'),
            hintText: tr('prop_room_example'),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          key: ValueKey('room-floor-$_floorValue'),
          initialValue: _floorValue,
          isExpanded: true,
          menuMaxHeight: 320,
          decoration: InputDecoration(
            labelText: tr('prop_floor'),
            helperText: tr('prop_floor_help'),
          ),
          items: [
            for (final f in roomFloorOptions(
              propertyFloors: widget.propertyFloors,
              current: _floorValue,
            ))
              DropdownMenuItem(value: f, child: Text(floorLabel(f))),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _floorValue = v);
          },
        ),
        const SizedBox(height: 14),
        Text(
          tr('prop_sharing_help'),
          style: TextStyle(color: c.muted, fontSize: 12),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var n = 1; n <= 6; n++)
              ChoiceChip(
                label: Text(n == 1 ? tr('prop_one_single') : '$n'),
                selected: !_more && _beds == n,
                onSelected: (_) => setState(() {
                  _more = false;
                  _beds = n;
                }),
              ),
            ChoiceChip(
              label: Text(tr('prop_seven_more')),
              selected: _more,
              onSelected: (_) => setState(() {
                _more = true;
                _beds = int.tryParse(_moreCtrl.text.trim()) ?? 7;
              }),
            ),
          ],
        ),
        if (_more) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _moreCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: wholeNumberFormatters,
            decoration: InputDecoration(
              labelText: tr('prop_people_seven'),
            ),
            onChanged: (v) =>
                setState(() => _beds = int.tryParse(v.trim()) ?? _beds),
          ),
        ],
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('prop_rent_whole')),
          subtitle: Text(
            _whole
                ? tr('prop_rent_whole_on')
                : tr('prop_rent_whole_off'),
          ),
          value: _whole,
          onChanged: (v) => setState(() => _whole = v),
        ),
        Row(
          children: [
            Expanded(
              child: TextField(onChanged: (_) => _clearError(), 
                controller: _rent,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: amountFormatters,
                decoration: InputDecoration(
                  labelText: tr('prop_rent_tariff'),
                  prefixText: '₹ ',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _billing,
                decoration: InputDecoration(labelText: tr('prop_billed')),
                items: [
                  for (final b in billingTypes)
                    DropdownMenuItem(value: b, child: Text(propLabel(b))),
                ],
                onChanged: (v) => setState(() => _billing = v ?? _billing),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _amenities,
          decoration: InputDecoration(
            labelText: tr('prop_amenities_opt'),
            hintText: tr('prop_amenities_hint'),
          ),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _notes,
          decoration: InputDecoration(labelText: tr('prop_notes_opt')),
        ),
        FormErrorLine(_error, gap: 10),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _save,
          child: Text(widget.initial == null ? tr('prop_save_room') : tr('prop_save_changes')),
        ),
      ],
    );
  }
}

/// Adds or edits a property: category, address and location, contact, and the owner's details.
class _PropertyForm extends StatefulWidget {
  const _PropertyForm({this.initial});

  final Property? initial;

  @override
  State<_PropertyForm> createState() => _PropertyFormState();
}

class _PropertyFormState extends State<_PropertyForm> {
  /// Only used when adding a property: turn on direct complaints for the hostel straight away.
  bool _directComplaints = false;

  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _address = TextEditingController(
    text: widget.initial?.address ?? '',
  );
  late final _state = TextEditingController(text: widget.initial?.state ?? '');
  late final _district = TextEditingController(
    text: widget.initial?.district ?? '',
  );
  late final _cityVillage = TextEditingController(
    text: widget.initial?.cityVillage ?? '',
  );
  late final _mandal = TextEditingController(
    text: widget.initial?.mandal ?? '',
  );
  late final _pin = TextEditingController(text: widget.initial?.pinCode ?? '');
  late final _lat = TextEditingController(
    text: widget.initial?.latitude?.toStringAsFixed(6) ?? '',
  );
  late final _lng = TextEditingController(
    text: widget.initial?.longitude?.toStringAsFixed(6) ?? '',
  );
  late final _phone = TextEditingController(text: widget.initial?.phone ?? '');
  late final _floors = TextEditingController(
    text: '${widget.initial?.floors ?? 1}',
  );
  late final _description = TextEditingController(
    text: widget.initial?.description ?? '',
  );
  late final _rent = TextEditingController(
    text: (widget.initial?.defaultRentCents ?? 0) > 0
        ? (widget.initial!.defaultRentCents / 100).toStringAsFixed(0)
        : '',
  );
  late final _notes = TextEditingController(text: widget.initial?.notes ?? '');
  late final _ownerName = TextEditingController(
    text: widget.initial?.ownerName ?? '',
  );
  late final _ownerPhone = TextEditingController(
    text: widget.initial?.ownerPhone ?? '',
  );
  late final _ownerEmail = TextEditingController(
    text: widget.initial?.ownerEmail ?? '',
  );
  late final _ownerAddress = TextEditingController(
    text: widget.initial?.ownerAddress ?? '',
  );
  late String _category = widget.initial?.category ?? propertyCategories.first;
  late bool _exact = widget.initial?.showExactLocation ?? false;

  /// The full address the map found for the last point picked. Offered when the typed address differs.
  String? _foundAddress;
  String? _error;
  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _address,
      _state,
      _district,
      _cityVillage,
      _mandal,
      _pin,
      _lat,
      _lng,
      _phone,
      _floors,
      _description,
      _rent,
      _notes,
      _ownerName,
      _ownerPhone,
      _ownerEmail,
      _ownerAddress,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickOwner() async {
    final c = await pickOneContact(context);
    if (c == null || !mounted) return;
    setState(() {
      _ownerName.text = c.name;
      _ownerPhone.text = c.phone;
    });
  }

  /// Opens the map. The owner can search, move the pin, or use the device's location; the address fields are then filled.
  Future<void> _pickOnMap() async {
    final start =
        double.tryParse(_lat.text.trim()) != null &&
            double.tryParse(_lng.text.trim()) != null
        ? LatLng(double.parse(_lat.text.trim()), double.parse(_lng.text.trim()))
        : null;
    final pick = await Navigator.of(context).push<MapPick>(
      MaterialPageRoute(builder: (_) => MapPickerScreen(initial: start)),
    );
    if (pick == null || !mounted) return;
    setState(() {
      _lat.text = pick.point.latitude.toStringAsFixed(6);
      _lng.text = pick.point.longitude.toStringAsFixed(6);
      final p = pick.place;
      if (p != null) {
        // The fields describe the new place, so they are replaced, not kept from the previous location.
        _state.text = p.state;
        _district.text = p.district;
        _cityVillage.text = p.cityVillage;
        _mandal.text = p.mandal;
        _pin.text = p.pinCode;
        if (p.displayName.isNotEmpty) {
          final typed = _address.text.trim();
          // Replace the address when it is empty or is still the address found last time.
          // A typed address is kept; the found one is offered below the field instead.
          if (typed.isEmpty || typed == _foundAddress)
            _address.text = p.displayName;
          _foundAddress = p.displayName;
        }
      }
    });
    if (pick.place == null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('prop_point_saved_no_addr'),
          ),
        ),
      );
    }
  }

  void _save() {
    final name = _name.text.trim();
    final floors = int.tryParse(_floors.text.trim());
    final pin = _pin.text.trim();
    final latText = _lat.text.trim();
    final lngText = _lng.text.trim();
    final lat = latText.isEmpty ? null : double.tryParse(latText);
    final lng = lngText.isEmpty ? null : double.tryParse(lngText);
    String? problem;
    if (name.isEmpty) {
      problem = tr('prop_err_name_prop');
    } else if (floors == null || floors < 1 || floors > 200) {
      problem = tr('prop_err_floors');
    } else if (pin.isNotEmpty && !RegExp(r'^\d{6}$').hasMatch(pin)) {
      problem = tr('prop_err_pin');
    } else if ((latText.isNotEmpty || lngText.isNotEmpty) &&
        (lat == null ||
            lng == null ||
            lat < -90 ||
            lat > 90 ||
            lng < -180 ||
            lng > 180)) {
      problem = tr('prop_err_latlng');
    } else if (_ownerName.text.trim().isEmpty ||
        !_validPhone(_ownerPhone.text)) {
      problem = tr('prop_err_owner');
    } else if (_ownerAddress.text.trim().isEmpty) {
      problem = tr('prop_err_owner_addr');
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final saved = Property(
      id: widget.initial?.id ?? _id(),
      name: name,
      category: _category,
      address: _address.text.trim(),
      state: _state.text.trim(),
      district: _district.text.trim(),
      cityVillage: _cityVillage.text.trim(),
      mandal: _mandal.text.trim(),
      pinCode: pin,
      latitude: lat,
      longitude: lng,
      showExactLocation: _exact && lat != null && lng != null,
      phone: _phone.text.trim(),
      floors: floors!,
      description: _description.text.trim(),
      defaultRentCents: _cents(_rent.text),
      notes: _notes.text.trim(),
      ownerName: _ownerName.text.trim(),
      ownerPhone: _ownerPhone.text.trim(),
      ownerEmail: _ownerEmail.text.trim(),
      ownerAddress: _ownerAddress.text.trim(),
    );
    // Adding a property also returns the direct-complaints choice; editing returns just the property.
    Navigator.of(context)
        .pop(widget.initial == null ? (saved, _directComplaints) : saved);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final hasPoint =
        double.tryParse(_lat.text.trim()) != null &&
        double.tryParse(_lng.text.trim()) != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('prop_kind_q'),
          style: TextStyle(color: c.muted, fontSize: 12),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final cat in propertyCategories)
              ChoiceChip(
                label: Text(propLabel(cat)),
                selected: _category == cat,
                onSelected: (_) => setState(() => _category = cat),
              ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(onChanged: (_) => _clearError(), 
          controller: _name,
          autofocus: widget.initial == null,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: tr('prop_name_req')),
        ),
        const SizedBox(height: 14),
        Text(
          tr('prop_address'),
          style: TextStyle(fontWeight: FontWeight.w800, color: c.ink),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _pickOnMap,
          icon: const Icon(Icons.map_rounded, size: 18),
          label: Text(
            hasPoint ? tr('prop_change_loc') : tr('prop_pick_loc'),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          hasPoint
              ? trf('prop_loc_saved', {'lat': _lat.text.trim(), 'lng': _lng.text.trim()})
              : tr('prop_loc_optional'),
          style: TextStyle(color: c.muted, fontSize: 12),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _address,
          onChanged: (_) => setState(() {}),
          textCapitalization: TextCapitalization.sentences,
          maxLines: 2,
          decoration: InputDecoration(labelText: tr('prop_full_address')),
        ),
        if (_foundAddress != null && _address.text.trim() != _foundAddress) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  trf('prop_found_on_map', {'addr': _foundAddress}),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _address.text = _foundAddress!),
                child: Text(tr('prop_use_it')),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(onChanged: (_) => _clearError(), 
                controller: _cityVillage,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr('prop_city_village')),
              ),
            const SizedBox(height: 12),
            TextField(onChanged: (_) => _clearError(), 
                controller: _mandal,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: tr('prop_mandal'),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(onChanged: (_) => _clearError(), 
                controller: _district,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr('prop_district')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(onChanged: (_) => _clearError(), 
                controller: _state,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr('prop_state')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _pin,
          keyboardType: TextInputType.number,
          inputFormatters: wholeNumberFormatters,
          decoration: InputDecoration(
            labelText: tr('prop_pin'),
            helperText: tr('prop_six_digits'),
          ),
        ),
        const SizedBox(height: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(onChanged: (_) => _clearError(), 
                controller: _lat,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                inputFormatters: signedDecimalFormatters,
                decoration: InputDecoration(
                  labelText: tr('prop_lat_opt'),
                ),
              ),
            const SizedBox(height: 12),
            TextField(onChanged: (_) => _clearError(), 
                controller: _lng,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                inputFormatters: signedDecimalFormatters,
                decoration: InputDecoration(
                  labelText: tr('prop_lng_opt'),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('prop_show_exact')),
          subtitle: Text(
            tr('prop_show_exact_sub'),
          ),
          value: _exact,
          onChanged: hasPoint ? (v) => setState(() => _exact = v) : null,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(onChanged: (_) => _clearError(), 
                controller: _phone,
                keyboardType: TextInputType.phone,
                inputFormatters: phoneFormatters,
                decoration: InputDecoration(labelText: tr('prop_phone')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(onChanged: (_) => _clearError(), 
                controller: _floors,
                keyboardType: TextInputType.number,
                inputFormatters: wholeNumberFormatters,
                decoration: InputDecoration(labelText: tr('prop_total_floors')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _rent,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: amountFormatters,
          decoration: InputDecoration(
            labelText: tr('prop_default_rent'),
            prefixText: '₹ ',
          ),
        ),
        const SizedBox(height: 18),
        Text(
          tr('prop_owner'),
          style: TextStyle(fontWeight: FontWeight.w800, color: c.ink),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _pickOwner,
          icon: const Icon(Icons.contacts_rounded, size: 18),
          label: Text(tr('prop_pick_owner')),
        ),
        const SizedBox(height: 10),
        TextField(onChanged: (_) => _clearError(), 
          controller: _ownerName,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: tr('prop_owner_name_req')),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _ownerPhone,
          keyboardType: TextInputType.phone,
          inputFormatters: phoneFormatters,
          decoration: InputDecoration(labelText: tr('prop_owner_mobile_req')),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _ownerEmail,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: tr('prop_owner_email_opt'),
          ),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _ownerAddress,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: tr('prop_owner_address_req')),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _description,
          decoration: InputDecoration(
            labelText: tr('prop_desc_opt'),
          ),
        ),
        const SizedBox(height: 12),
        TextField(onChanged: (_) => _clearError(), 
          controller: _notes,
          decoration: InputDecoration(labelText: tr('prop_notes_opt')),
        ),
        FormErrorLine(_error, gap: 10),
        if (widget.initial == null) ...[
          const SizedBox(height: 8),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _directComplaints,
            onChanged: (v) => setState(() => _directComplaints = v ?? false),
            title: Text(tr('prop_accept_direct')),
            subtitle: Text(
              tr('prop_accept_direct_sub'),
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
          ),
        ],
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _save,
          child: Text(
            widget.initial == null ? tr('prop_save_property') : tr('prop_save_changes'),
          ),
        ),
      ],
    );
  }
}
