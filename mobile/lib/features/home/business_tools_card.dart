import 'package:material_ui/material_ui.dart';

import '../../core/business/business_profile.dart';
import '../../core/i18n.dart';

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
