import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/business/business_profile.dart';
import '../../core/i18n.dart';
import '../settings/business_type_row.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Label of a module, reusing the labels the Services menu already shows.
String businessModuleLabel(AppModule m) => switch (m) {
  AppModule.ledger => tr('nav_credit_book'),
  AppModule.loans => tr('money_loans'),
  AppModule.property => tr('ledger_svc_sec_property'),
  AppModule.groups => tr('ledger_svc_groups'),
  AppModule.farm => tr('farm_title'),
  AppModule.vault => tr('nav_vault'),
  AppModule.tools => tr('nav_calculators'),
  AppModule.fees => tr('fee_title_plans'),
  AppModule.billing => tr('trade_billing'),
  AppModule.tables => tr('trade_tables'),
  AppModule.stock => tr('desk_stock'),
};

IconData businessModuleIcon(AppModule m) => switch (m) {
  AppModule.ledger => Icons.menu_book_rounded,
  AppModule.loans => Icons.account_balance_rounded,
  AppModule.property => Icons.apartment_rounded,
  AppModule.groups => Icons.groups_rounded,
  AppModule.farm => Icons.agriculture_rounded,
  AppModule.vault => Icons.lock_rounded,
  AppModule.tools => Icons.calculate_outlined,
  AppModule.fees => Icons.school_outlined,
  AppModule.billing => Icons.receipt_long_outlined,
  AppModule.tables => Icons.table_restaurant_outlined,
  AppModule.stock => Icons.inventory_2_outlined,
};

/// Home shortcuts for the chosen business type, most important first. Invites a choice if none was made.
class BusinessToolsCard extends StatefulWidget {
  const BusinessToolsCard({super.key, this.hasQuickActions = false});
  final bool hasQuickActions;

  @override
  State<BusinessToolsCard> createState() => _BusinessToolsCardState();
}

class _BusinessToolsCardState extends State<BusinessToolsCard> {
  List<AppModule> _modules = const [];
  bool _chosen = true;
  BusinessKind _kind = BusinessKind.personal;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final kind = await BusinessProfileStore.load();
    final chosen = await BusinessProfileStore.isChosen();
    if (!mounted) return;
    setState(() {
      _kind = kind;
      _modules = visibleModulesFor(kind);
      _chosen = chosen;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    if (_modules.isEmpty && _chosen) return const SizedBox.shrink();
    return MonovaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  businessKindLabel(_kind),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (_chosen)
                IconButton(
                  tooltip: tr('bp_pick_title'),
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: _choose,
                ),
            ],
          ),
          if (!_chosen)
            TextButton(onPressed: _choose, child: Text(tr('bp_pick_title'))),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (_kind == BusinessKind.personal)
                ActionChip(
                  avatar: const Icon(Icons.manage_search),
                  label: Text(tr('prop_map_search')),
                  onPressed: () => context.push('/voice-search'),
                ),
              for (final m in _modules.take(
                _kind == BusinessKind.personal ? 2 : 6,
              ))
                if (!widget.hasQuickActions || m != AppModule.ledger)
                  ActionChip(
                    avatar: Icon(
                      businessModuleIcon(m),
                      size: 18,
                      color: c.muted,
                    ),
                    label: Text(businessModuleLabel(m)),
                    onPressed: () => context.push(m.routePrefix!),
                  ),
              if (_kind != BusinessKind.personal)
                ActionChip(
                  avatar: const Icon(Icons.groups_outlined),
                  label: Text(tr('desk_team')),
                  onPressed: () => context.push(
                    '/register?desk=${switch (_kind) {
                      BusinessKind.organisation => 'fees',
                      BusinessKind.hotel || BusinessKind.propertyOwner => 'rooms',
                      BusinessKind.restaurant => 'tables',
                      _ => 'stock',
                    }}',
                  ),
                ),
              if (!widget.hasQuickActions)
                ActionChip(
                  avatar: const Icon(Icons.apps),
                  label: Text(tr('nav_all_services')),
                  onPressed: () => context.push('/services'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _choose() async {
    final picked = await FormSheet.show<BusinessKind>(
      context,
      title: tr('bp_pick_title'),
      child: BusinessChooser(current: _kind),
    );
    if (picked == null || !mounted) return;
    await BusinessProfileStore.save(picked);
    if (mounted) await _load();
  }
}
