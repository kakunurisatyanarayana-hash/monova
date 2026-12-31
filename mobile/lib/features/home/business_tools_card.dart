import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/business/business_profile.dart';
import '../../core/i18n.dart';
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
  _ => '',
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
  _ => Icons.circle_outlined,
};

/// Home shortcuts for the chosen business type, most important first. Invites a choice if none was made.
class BusinessToolsCard extends StatefulWidget {
  const BusinessToolsCard({super.key});

  @override
  State<BusinessToolsCard> createState() => _BusinessToolsCardState();
}

class _BusinessToolsCardState extends State<BusinessToolsCard> {
  List<AppModule> _modules = const [];
  bool _chosen = true;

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
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (!_modules.take(6).contains(AppModule.billing))
                ActionChip(
                  avatar: Icon(Icons.restaurant, size: 18, color: c.muted),
                  label: Text(tr('trade_hotel')),
                  onPressed: () => context.push('/billing'),
                )
              else
                ActionChip(
                  avatar: Icon(Icons.restaurant_menu, size: 18, color: c.muted),
                  label: Text(tr('trade_menu')),
                  onPressed: () => context.push('/menu'),
                ),
              for (final m in _modules.take(6))
                ActionChip(
                  avatar: Icon(businessModuleIcon(m), size: 18, color: c.muted),
                  label: Text(businessModuleLabel(m)),
                  onPressed: () => context.push(m.routePrefix!),
                ),
            ],
          ),
          if (!_chosen)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton.icon(
                icon: const Icon(Icons.storefront_outlined, size: 18),
                label: Text(tr('bp_pick_title')),
                onPressed: () async {
                  await context.push('/settings');
                  if (mounted) _load();
                },
              ),
            ),
        ],
      ),
    );
  }
}
