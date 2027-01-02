import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/business/business_profile.dart';
import '../../core/business/dining.dart';
import '../../core/business/menu.dart';
import '../../core/data_revision.dart';
import '../../core/fees/fee_plan.dart';
import '../../core/fees/fee_store.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/property_store.dart';
import '../../core/record_book.dart';
import '../../core/rent_status.dart';
import '../../core/ui/monova_components.dart';

typedef WorkFigure = ({String label, String value, String route});

/// These operational totals are never added to manually recorded income.
Future<WorkFigure> workFigure(BusinessKind kind, DateTime now) async {
  switch (kind) {
    case BusinessKind.shop:
    case BusinessKind.restaurant:
      final tickets = await DiningStore.load();
      if (kind == BusinessKind.restaurant &&
          tickets.isEmpty &&
          (await FoodMenuStore.load()).isEmpty) {
        return (
          label: tr('trade_menu'),
          value: tr('trade_add'),
          route: '/menu',
        );
      }
      final open = tickets.where((t) => t.open).length;
      final collected = DiningDay(tickets, now).collected;
      return (
        label:
            "${tr('mcal_today')} · ${tr('trade_paid')} · ${tr('trade_open')} $open",
        value: money(collected / 100),
        route: '/billing',
      );
    case BusinessKind.organisation:
      final plans = await FeeStore.loadPlans();
      if (plans.isEmpty) {
        return (
          label: tr('fee_title_plans'),
          value: tr('fee_new_plan'),
          route: '/fees',
        );
      }
      final totals = FeeTotals(plans.expand((p) => p.summariesFor(now).values));
      return (
        label:
            "${tr('trade_feeBalance')} · ${tr('home_overdue')} ${money(totals.overdue / 100)}",
        value: money(totals.remaining / 100),
        route: '/fees',
      );
    case BusinessKind.propertyOwner:
    case BusinessKind.hotel:
      final book = await PropertyStore.load();
      if (!book.rooms.any((r) => !r.archived)) {
        return (
          label: tr('home_rooms'),
          value: tr('prop_add_room'),
          route: '/property',
        );
      }
      final due = rentDueRows(book, now);
      final late = due.where((r) => r.kind == RentDueKind.overdue).length;
      return (
        label: "${tr('home_rent_due')} · ${tr('home_overdue')} $late",
        value: '${due.length}',
        route: '/rent-due',
      );
    case BusinessKind.personal:
      throw ArgumentError.value(kind);
  }
}

class WorkSummary extends StatefulWidget {
  const WorkSummary(this.kind, {super.key});
  final BusinessKind kind;
  @override
  State<WorkSummary> createState() => _WorkSummaryState();
}

class _WorkSummaryState extends State<WorkSummary> {
  late Future<WorkFigure> result;
  Future<WorkFigure> read() =>
      RecordBook.current.run(() => workFigure(widget.kind, DateTime.now()));
  @override
  void initState() {
    super.initState();
    result = read();
    dataRevision.addListener(refresh);
  }

  void refresh() {
    final next = read();
    setState(() {
      result = next;
    });
  }

  @override
  void didUpdateWidget(WorkSummary oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind) result = read();
  }

  @override
  void dispose() {
    dataRevision.removeListener(refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<WorkFigure>(
    future: result,
    builder: (context, s) {
      if (s.hasError) {
        return TextButton(onPressed: refresh, child: Text(tr('trade_retry')));
      }
      final f = s.data;
      if (f == null) return const LinearProgressIndicator();
      return MonovaStatTile(
        label: f.label,
        value: f.value,
        onTap: () => context.push(f.route),
      );
    },
  );
}
