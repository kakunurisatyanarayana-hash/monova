import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';

import 'package:go_router/go_router.dart';

import '../../core/credit_ledger.dart';
import '../../core/data_revision.dart';
import '../../core/entry_store.dart';
import '../../core/format.dart';
import '../../core/property_store.dart';
import '../../core/rent_status.dart';
import '../../core/theme.dart';
import '../../core/ui/monova_components.dart';
import '../../core/workspace.dart';
import '../entries/entries_screens.dart';

/// The dashboard for a business workspace: Hostel, Commercial business or Vendor.
/// Shows the figures that matter for that workspace, worked out from the saved records, and the links to its pages.
class WorkspaceDashboard extends StatefulWidget {
  const WorkspaceDashboard({
    super.key,
    required this.role,
    this.loadAccounts = CreditLedgerStore.load,
  });
  final Future<List<CreditAccount>> Function() loadAccounts;

  final Workspace role;

  @override
  State<WorkspaceDashboard> createState() => _WorkspaceDashboardState();
}

class _WorkspaceDashboardState extends State<WorkspaceDashboard> {
  // Hostel
  int _rooms = 0;
  int _freeBeds = 0;
  int _rentDueCount = 0;
  int _rentOverdueCount = 0;
  List<RentDueRow> _rentRows = const [];

  // Commercial and vendor
  int _customersOweYou = 0;
  int _supplierDue = 0;
  int _generation = 0;
  bool _loading = true;
  bool _failed = false;
  int _monthIncome = 0;
  int _monthSpent = 0;

  @override
  void initState() {
    super.initState();
    _load();
    dataRevision.addListener(_load);
  }

  @override
  void dispose() {
    dataRevision.removeListener(_load);
    super.dispose();
  }

  @override
  void didUpdateWidget(WorkspaceDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.role != widget.role) {
      _loading = true;
      _load();
    }
  }

  Future<void> _load() async {
    final generation = ++_generation;
    try {
      await _read(generation);
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _read(int generation) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (widget.role == Workspace.hostel) {
      final (book, _) = await PropertyStore.loadWithRetention(now);
      var rooms = 0;
      var free = 0;
      for (final room in book.rooms) {
        if (room.archived) continue;
        rooms++;
        free += snapshotRoom(room, book.tenancies, today).availableBeds;
      }
      final due = rentDueRows(book, now);
      if (mounted && generation == _generation) {
        setState(() {
          _loading = _failed = false;
          _rooms = rooms;
          _freeBeds = free;
          _rentRows = due;
          _rentDueCount = due.length;
          _rentOverdueCount = due
              .where((r) => r.kind == RentDueKind.overdue)
              .length;
        });
      }
      return;
    }
    final accounts = await widget.loadAccounts();
    final entries = await EntryStore.loadEntries();
    var owed = 0;
    var payable = 0;
    for (final a in accounts) {
      final due = computeStatement(a, today).totalCents;
      // An advance reverses the direction of this account. Never net one
      // person's credit against another person's outstanding bill.
      if (a.iOwe == (due > 0)) {
        payable += due.abs();
      } else {
        owed += due.abs();
      }
    }
    var income = 0;
    var spent = 0;
    for (final e in entries) {
      if (e.date.year != now.year || e.date.month != now.month) continue;
      if (e.isLoanReceipt) continue;
      if (e.isIncomeEntry) {
        income += e.cents;
      } else {
        spent += e.cents;
      }
    }
    if (mounted && generation == _generation) {
      setState(() {
        _customersOweYou = owed;
        _loading = _failed = false;
        _supplierDue = payable;
        _monthIncome = income;
        _monthSpent = spent;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final isHostel = widget.role == Workspace.hostel;
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_failed) {
      return Center(
        child: TextButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh),
          label: Text('${tr('trade_load')} ${tr('trade_retry')}'),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        // The headline figure for this workspace.
        if (isHostel)
          MonovaHeroFigure(
            label: tr('home_beds_free'),
            value: '$_freeBeds',
            color: _freeBeds > 0 ? c.accentStart : c.warning,
          )
        else
          InkWell(
            onTap: () => context.push('/ledger'),
            child: MonovaHeroFigure(
              label: tr('home_customers_owe'),
              value: money(_customersOweYou / 100),
              color: _customersOweYou > 0 ? c.warning : c.accentStart,
            ),
          ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final scaled = MediaQuery.textScalerOf(context).scale(160);
            final columns = width >= 3 * scaled + 16 ? 3 : 1;
            final stats = isHostel
                ? [
                    MonovaStatTile(
                      label: tr('home_rooms'),
                      icon: Icons.meeting_room_outlined,
                      value: '$_rooms',
                      onTap: () => context.push('/property'),
                    ),
                    MonovaStatTile(
                      label: tr('home_rent_due'),
                      icon: Icons.event_outlined,
                      value: '$_rentDueCount',
                      color: c.warning,
                      onTap: () => context.push('/rent-due'),
                    ),
                    MonovaStatTile(
                      label: tr('home_overdue'),
                      icon: Icons.warning_amber_rounded,
                      value: '$_rentOverdueCount',
                      color: _rentOverdueCount > 0 ? c.expense : c.ink,
                      onTap: () => context.push('/rent-due'),
                    ),
                  ]
                : [
                    MonovaStatTile(
                      label: tr('home_you_owe'),
                      icon: Icons.people_outline,
                      value: money(_supplierDue / 100),
                      onTap: () => context.push('/ledger'),
                    ),
                    MonovaStatTile(
                      label: tr('home_income_this_month'),
                      icon: Icons.south_west_rounded,
                      value: money(_monthIncome / 100),
                      color: c.income,
                      onTap: () => context.push('/entries'),
                    ),
                    MonovaStatTile(
                      label: tr('home_spent_month'),
                      icon: Icons.north_east_rounded,
                      value: money(_monthSpent / 100),
                      color: c.expense,
                      onTap: () => context.push('/entries'),
                    ),
                  ];
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final stat in stats)
                  SizedBox(
                    width: (width - (columns - 1) * 8) / columns,
                    child: stat,
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        MonovaActionRow(
          primary: MonovaAction(
            label: tr('shell_record_spending'),
            icon: Icons.north_east_rounded,
            onPressed: () => showLocalMoneyEntry(context, income: false),
          ),
          secondary: [
            MonovaAction(
              label: tr('shell_record_income'),
              icon: Icons.south_west_rounded,
              onPressed: () => showLocalMoneyEntry(context, income: true),
            ),
            MonovaAction(
              label: tr('money_report'),
              icon: Icons.bar_chart_rounded,
              onPressed: () => context.push('/monthly-review'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          tr('home_pages_for_ws'),
          style: TextStyle(color: c.ink, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        MonovaRecordGroup(
          children: [
            for (final d in widget.role.destinations)
              MonovaRecordRow(
                letter: d.$1.isEmpty ? '?' : d.$1[0],
                title: d.$1,
                subtitle: tr('home_open'),
                amount: '',
                onTap: () => context.push(d.$3),
              ),
          ],
        ),
        if (isHostel && _rentRows.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            tr('home_rent_to_collect'),
            style: TextStyle(color: c.ink, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          MonovaRecordGroup(
            children: [
              for (final r in _rentRows)
                MonovaRecordRow(
                  letter: r.tenancy.name.isEmpty ? '?' : r.tenancy.name[0],
                  title: r.tenancy.name,
                  subtitle:
                      '${r.room == null ? tr('home_room') : trf('home_room_n', {'n': r.room!.number})} · ${r.kind == RentDueKind.overdue ? tr('home_overdue_l') : (r.kind == RentDueKind.today ? tr('home_due_today') : tr('home_due_soon_l'))}',
                  amount: money(r.status.owedCents / 100),
                  amountColor: r.kind == RentDueKind.overdue
                      ? c.expense
                      : c.ink,
                  onTap: () => context.push(
                    r.tenancy.personId.isEmpty
                        ? '/property/${r.tenancy.propertyId}'
                        : '/person/${r.tenancy.personId}',
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        Center(
          child: TextButton(
            onPressed: () => context.push('/services'),
            child: Text(tr('nav_all_services')),
          ),
        ),
      ],
    );
  }
}
