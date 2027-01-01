import 'package:monova_app/features/desk/staff_screen.dart';
import 'package:monova_app/features/desk/desk_screen.dart';
import 'package:monova_app/features/tools/tools_screens.dart';
import 'package:monova_app/features/tools/currency_converter_screen.dart';
import 'package:monova_app/features/dining/dining_screen.dart';
import 'package:monova_app/features/dining/food_menu_screen.dart';
import 'package:monova_app/features/setup/setup_screens.dart';
import 'package:monova_app/features/entries/quick_add_screen.dart';
import 'package:monova_app/features/vault/vault_screen.dart';
import 'package:monova_app/features/home/home_screen.dart';
import 'package:monova_app/features/fees/fee_plans_screen.dart';
import 'package:monova_app/core/i18n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:monova_app/core/theme.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/features/entries/entries_screens.dart';
import 'package:monova_app/features/entries/monthly_review_screen.dart';
import 'package:monova_app/features/entries/purchases_screen.dart';
import 'package:monova_app/features/ledger/ledger_screens.dart';
import 'package:monova_app/features/ledger/ledger_activity_screen.dart';
import 'package:monova_app/features/credit/personal_credit_screen.dart';
import 'package:monova_app/features/money/money_accounts_screen.dart';
import 'package:monova_app/features/money/money_hub.dart';
import 'package:monova_app/features/loans/loans_screen.dart';
import 'package:monova_app/features/groups_local/local_groups_screen.dart';
import 'package:monova_app/features/property/property_screens.dart';
import 'package:monova_app/features/property/rent_due_screen.dart';
import 'package:monova_app/features/plans/plans_screen.dart';
import 'package:monova_app/features/plans/sip_screen.dart';
import 'package:monova_app/features/documents/documents_screen.dart';
import 'package:monova_app/features/vault/vault_hub.dart';
import 'package:monova_app/features/cards/saved_cards_screen.dart';
import 'package:monova_app/features/birthdays/birthdays_screen.dart';
import 'package:monova_app/features/reminders/reminders_screen.dart';
import 'package:monova_app/features/notifications/notification_screen.dart';
import 'package:monova_app/features/settings/settings_screen.dart';
import 'package:monova_app/features/backup/backup_screen.dart';
import 'package:monova_app/features/services/services_screen.dart';
import 'package:monova_app/features/farm/farm_home.dart';
import 'package:monova_app/features/health/health_screen.dart';
import 'package:monova_app/features/tools/calculator_screen.dart';
import 'package:monova_app/features/tools/unit_converter_screen.dart';
import 'package:monova_app/features/tools/time_calculator_screen.dart';
import 'package:monova_app/features/tools/age_calculator_screen.dart';
import 'package:monova_app/features/tools/rent_calculator_screen.dart';
import 'package:monova_app/features/tools/loan_calculator_screen.dart';
import 'package:monova_app/features/tools/income_tax_screen.dart';
import 'package:monova_app/features/tools/world_clocks_screen.dart';
import 'package:monova_app/features/tools/panchang_calendar_screen.dart';
import 'package:monova_app/features/qr/qr_tools.dart';
import 'package:monova_app/features/auth/auth_screen.dart';
import 'package:monova_app/features/cloud/owner_account_screen.dart';
import 'package:monova_app/features/report/report_screen.dart';

// Layout smoke coverage for top-level local pages. Record-specific forms and
// external account/device workflows have their own tests and native checks.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AgriStore.testStorage = MemoryAgriStorage();
  });
  final pages = <String, Widget Function()>{
    if (const bool.fromEnvironment('FULL_LAYOUT')) ...{
      'ToolsScreen': () => const ToolsScreen(),
      'SplitCalculatorScreen': () => const SplitCalculatorScreen(),
      'CurrencyConverterScreen': () => const CurrencyConverterScreen(),
      'DiningScreen': () => const DiningScreen(),
      'FoodMenuScreen': () => const FoodMenuScreen(),
      'SetupScreen': () => const SetupScreen(),
      'QuickAddScreen': () => const QuickAddScreen(),
      'VaultScreen': () => const VaultScreen(),
      'HomeScreen': () => const HomeScreen(),
      'DiningTables': () => const DiningScreen(tables: true),
      'FarmLabour': () => const FarmHomeScreen(initialIndex: 1),
      'FarmCrops': () => const FarmHomeScreen(initialIndex: 2),
    },
    'StaffScreen': () => const StaffScreen(),
    'DeskScreen': () => const DeskScreen(),
    'FeePlansScreen': () => const FeePlansScreen(),
    'EntriesScreen': () => const EntriesScreen(),
    'MonthlyReviewScreen': () => const MonthlyReviewScreen(),
    'PurchasesScreen': () => const PurchasesScreen(),
    'LedgerScreen': () => const LedgerScreen(),
    'LedgerActivityScreen': () => const LedgerActivityScreen(),
    'PersonalCreditScreen': () => const PersonalCreditScreen(),
    'MoneyAccountsScreen': () => const MoneyAccountsScreen(),
    'MoneyHubScreen': () => const MoneyHubScreen(),
    'LoanTrackerScreen': () => const LoanTrackerScreen(),
    'LocalGroupsScreen': () => const LocalGroupsScreen(),
    'PropertiesScreen': () => const PropertiesScreen(),
    'RentDueScreen': () => const RentDueScreen(),
    'PlansScreen': () => const PlansScreen(),
    'SipScreen': () => const SipScreen(),
    'DocumentsScreen': () => const DocumentsScreen(),
    'VaultHubScreen': () => const VaultHubScreen(),
    'SavedCardsScreen': () => const SavedCardsScreen(),
    'BirthdaysScreen': () => const BirthdaysScreen(),
    'RemindersScreen': () => const RemindersScreen(),
    'NotificationCenterScreen': () => const NotificationCenterScreen(),
    'SettingsScreen': () => const SettingsScreen(),
    'BackupScreen': () => const BackupScreen(),
    'ServicesScreen': () => const ServicesScreen(),
    'FarmHomeScreen': () => const FarmHomeScreen(),
    'HealthScreen': () => const HealthScreen(),
    'CalculatorScreen': () => const CalculatorScreen(),
    'UnitConverterScreen': () => const UnitConverterScreen(),
    'TimeCalculatorScreen': () => const TimeCalculatorScreen(),
    'AgeCalculatorScreen': () => const AgeCalculatorScreen(),
    'GstCalculatorScreen': () => const GstCalculatorScreen(),
    'RentCalculatorScreen': () => const RentCalculatorScreen(),
    'EmiCalculatorScreen': () => const EmiCalculatorScreen(),
    'InterestCalculatorScreen': () => const InterestCalculatorScreen(),
    'LoanCalculatorScreen': () => const LoanCalculatorScreen(),
    'IncomeTaxScreen': () => const IncomeTaxScreen(),
    'WorldClocksScreen': () => const WorldClocksScreen(),
    'PanchangCalendarScreen': () => const PanchangCalendarScreen(),
    'QrHubScreen': () => const QrHubScreen(),
    'AuthScreen': () => const AuthScreen(),
    'OwnerAccountScreen': () => const OwnerAccountScreen(),
    'ReportScreen': () => const ReportScreen(),
  };
  for (final (size, scale, language, brightness) in [
    if (const bool.fromEnvironment('FULL_LAYOUT'))
      for (final lang in AppLang.values) ...[
        (const Size(320, 568), 1.4, lang, Brightness.light),
        (const Size(800, 1280), 1.25, lang, Brightness.dark),
        (const Size(1024, 640), 1.25, lang, Brightness.light),
        (const Size(740, 360), 1.25, lang, Brightness.dark),
      ]
    else ...const [
      (Size(360, 800), 1.0, AppLang.en, Brightness.light),
      (Size(320, 640), 1.35, AppLang.en, Brightness.light),
      (Size(360, 720), 1.25, AppLang.te, Brightness.dark),
      (Size(1024, 660), 1.2, AppLang.hi, Brightness.light),
    ],
  ]) {
    for (final entry in pages.entries) {
      testWidgets('${entry.key} fits $size ${language.name} at $scale', (
        tester,
      ) async {
        final original = currentLang;
        addTearDown(() => currentLang = original);
        currentLang = language;
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              theme: MonovaTheme.build(brightness),
              home: Directionality(
                textDirection: language == AppLang.ur
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: Material(child: entry.value()),
              ),
            ),
          ),
        );
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(tester.takeException(), isNull, reason: entry.key);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
