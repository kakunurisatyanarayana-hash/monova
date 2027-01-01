import '../features/desk/live_host.dart';
import '../features/desk/staff_screen.dart';
import '../features/dining/dining_screen.dart';
import '../features/desk/desk_screen.dart';
import '../core/business/operations.dart';
import '../features/dining/food_menu_screen.dart';
import '../features/voice/voice_search_screen.dart';
import '../features/voice/voice_widget_screen.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/i18n.dart';
import '../core/test_backend.dart';
import '../core/api_client.dart';
import '../core/page_width.dart';
import '../core/theme.dart';
import '../core/data_revision.dart';
import '../features/accounts/accounts_screen.dart';
import '../features/activity/activity_screen.dart';
import '../features/auth/auth_screen.dart';
import '../features/backup/backup_screen.dart';
import '../features/cards/saved_cards_screen.dart';
import '../features/entries/entries_screens.dart';
import '../features/entries/monthly_review_screen.dart';
import '../features/entries/purchases_screen.dart';
import '../features/property/property_person.dart';
import '../features/property/property_screens.dart';
import '../features/property/rent_due_screen.dart';
import '../features/ledger/ledger_screens.dart';
import '../features/ledger/duplicate_review_screen.dart';
import '../features/credit/personal_credit_screen.dart';
import '../features/ledger/ledger_activity_screen.dart';
import '../features/signup/signup_screen.dart';
import '../features/groups/group_screens.dart';
import '../features/fees/fee_plan_screen.dart';
import '../features/fees/fee_plans_screen.dart';
import '../features/fees/fee_setup_screen.dart';
import '../features/fees/student_fees_screen.dart';
import '../features/groups_local/local_groups_screen.dart';
import '../features/home/home_screen.dart';
import '../features/money/money_accounts_screen.dart';
import '../features/money/money_hub.dart';
import '../features/documents/documents_screen.dart';
import '../features/loans/loans_screen.dart';
import '../features/plans/sip_screen.dart';
import '../features/qr/guest_screens.dart';
import '../features/qr/invitation_screens.dart';
import '../features/qr/qr_tools.dart';
import '../features/plans/plans_screen.dart';
import '../features/report/report_screen.dart';
import '../features/birthdays/birthdays_screen.dart';
import '../features/entries/quick_add_screen.dart';
import '../features/reminders/reminders_screen.dart';
import '../features/insights/insights_screen.dart';
import '../features/lending/lending_screens.dart';
import '../features/planning/planning_screen.dart';
import '../features/recurring/recurring_screen.dart';
import '../features/services/services_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/shell/main_shell.dart';
import '../features/farm/farm_home.dart';
import '../features/health/health_screen.dart';
import '../features/tools/age_and_rent_screens.dart';
import '../features/tools/calculator_screen.dart';
import '../features/tools/currency_converter_screen.dart';
import '../features/tools/time_calculator_screen.dart';
import '../features/tools/panchang_calendar_screen.dart';
import '../features/tools/unit_converter_screen.dart';
import '../features/tools/world_clocks_screen.dart';
import '../features/market/live_market_screen.dart';
import '../features/property/hostel_screens.dart';
import '../features/notifications/notification_screen.dart';
import '../features/cloud/owner_account_screen.dart';
import '../features/public/public_complaint_screens.dart';
import '../core/public_complaints.dart';
import '../features/tools/income_tax_screen.dart';
import '../features/tools/loan_calculator_screen.dart';
import '../features/tools/tools_screens.dart';
import '../features/vault/vault_screen.dart';
import '../features/vault/vault_hub.dart';
import '../core/profile_store.dart';
import '../features/setup/setup_screens.dart';
import '../state/providers.dart';

/// Pages that are forms or calculators read best at a fixed width, centred, on wide screens.
Widget _form(Widget child) => PageWidth(maxWidth: 760, child: child);

Map<String, dynamic>? _voiceParams(GoRouterState state) =>
    state.extra is Map ? Map<String, dynamic>.from(state.extra as Map) : null;

/// Switch the nested page in one frame. The shell and its navigator stay
/// mounted, including when an unrelated record is saved under a dialog.
GoRoute shellPage({
  required String path,
  required Widget Function(BuildContext, GoRouterState) builder,
}) => GoRoute(
  path: path,
  pageBuilder: (context, state) {
    final content = builder(context, state);
    // Keep screens that refresh their own data mounted. Otherwise every save
    // also discards search, filters and dates or replays a voice draft.
    final live = const {
      '/home',
      '/services',
      '/staff',
      '/register',
      '/ledger',
      '/ledger/:id',
      '/entries',
      '/monthly-review',
      '/reminders',
      '/notifications',
    }.contains(path);
    return NoTransitionPage<dynamic>(
      key: state.pageKey,
      name: path,
      child: ColoredBox(
        color: context.monova.base,
        child: live
            ? content
            : ValueListenableBuilder<int>(
                valueListenable: dataRevision,
                child: content,
                builder: (_, version, child) =>
                    KeyedSubtree(key: ValueKey(version), child: child!),
              ),
      ),
    );
  },
);

final routerProvider = Provider<GoRouter>((ref) {
  // Read, not watch: watching would rebuild the whole router on every session change and send people back to the start.
  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final loc = state.matchedLocation;
      // Public pages opened from a QR code or a status link: no app setup, no sign-in.
      if (loc == complaintFormRoute || loc == trackRoute) return null;
      // Deep links (for example a reload on /groups in the browser) keep their page while the session restores.
      if (ApiConfig.offline && loc == '/auth') {
        return testBackendEnabled ? '/sign-up' : '/tools';
      }
      // First open with no profile yet: ask for the name before anything else.
      final profile = ref.read(profileProvider);
      if (ApiConfig.offline &&
          profile.loaded &&
          !profile.failed &&
          profile.profile == null &&
          loc != '/setup' &&
          loc != '/backup' &&
          loc != '/') {
        return '/setup';
      }
      if (loc == '/auth' && session.isSignedIn) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const _Splash()),
      GoRoute(path: '/auth', builder: (_, _) => const AuthScreen()),
      GoRoute(path: '/setup', builder: (_, _) => const SetupScreen()),
      GoRoute(
        path: complaintFormRoute,
        builder: (_, s) {
          final q = readFormQuery(s.uri.queryParameters);
          if (q == null) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(tr('qr_link_incomplete')),
                ),
              ),
            );
          }
          return ComplaintFormPage(
            code: q.code,
            room: q.room,
            floor: q.floor,
            phone: q.phone,
            hostelName: q.hostelName,
          );
        },
      ),
      GoRoute(
        path: trackRoute,
        builder: (_, s) =>
            ComplaintStatusPage(token: s.uri.queryParameters['t'] ?? ''),
      ),
      // Everything below sits inside the app frame, so the menu and top bar stay visible on web and desktop.
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          shellPage(
            path: '/voice-search',
            builder: (_, s) => VoiceSearchScreen(
              query: s.extra is String
                  ? s.extra! as String
                  : s.uri.queryParameters['q'] ?? '',
              scope: s.uri.queryParameters['scope'] ?? 'all',
              filter: s.uri.queryParameters['filter'],
            ),
          ),
          shellPage(path: '/home', builder: (_, _) => const HomeScreen()),
          shellPage(
            path: '/activity',
            builder: (_, _) => RequiresAccount(
              title: tr('nav_activity'),
              child: ActivityScreen(),
            ),
          ),
          shellPage(path: '/staff', builder: (_, _) => const StaffScreen()),
          shellPage(
            path: '/register',
            builder: (_, state) => DeskScreen(
              initial: Desk.values.firstWhere(
                (d) => d.name == state.uri.queryParameters['desk'],
                orElse: () => Desk.stock,
              ),
            ),
          ),
          shellPage(
            path: '/menu',
            builder: (_, state) => FoodMenuScreen(
              initialQuery: state.extra is String ? state.extra! as String : '',
            ),
          ),
          shellPage(
            path: '/billing',
            builder: (_, _) => LiveHost(Desk.tables, const DiningScreen()),
          ),
          shellPage(
            path: '/tables',
            builder: (_, _) =>
                LiveHost(Desk.tables, const DiningScreen(tables: true)),
          ),
          shellPage(
            path: '/fees',
            builder: (_, _) => LiveHost(Desk.fees, const FeePlansScreen()),
          ),
          shellPage(
            path: '/fees/:id',
            builder: (_, s) =>
                LiveHost(Desk.fees, FeePlanScreen(id: s.pathParameters['id']!)),
          ),
          shellPage(
            path: '/fees/:id/setup',
            builder: (_, s) => LiveHost(
              Desk.fees,
              FeeSetupScreen(id: s.pathParameters['id']!),
            ),
          ),
          shellPage(
            path: '/fees/:id/student/:sid',
            builder: (_, s) => LiveHost(
              Desk.fees,
              StudentFeesScreen(
                planId: s.pathParameters['id']!,
                studentId: s.pathParameters['sid']!,
              ),
            ),
          ),
          // The offline build keeps groups on the device; the online build uses the server.
          shellPage(
            path: '/groups',
            builder: (_, _) => ApiConfig.offline
                ? const LocalGroupsScreen()
                : const GroupsScreen(),
          ),
          shellPage(
            path: '/groups/:id',
            builder: (_, s) => ApiConfig.offline
                ? LocalGroupDetailScreen(id: s.pathParameters['id']!)
                : RequiresAccount(
                    title: tr('farm_kind_group'),
                    child: GroupDetailScreen(id: s.pathParameters['id']!),
                  ),
          ),
          shellPage(
            path: '/insights',
            builder: (_, _) => RequiresAccount(
              title: tr('nav_insights'),
              child: InsightsScreen(),
            ),
          ),
          shellPage(
            path: '/accounts',
            builder: (_, _) => const MoneyAccountsScreen(),
          ),
          shellPage(
            path: '/accounts/:id',
            builder: (_, s) => RequiresAccount(
              title: tr('nav_accounts'),
              child: AccountDetailScreen(id: s.pathParameters['id']!),
            ),
          ),
          shellPage(
            path: '/cards',
            builder: (_, _) => const MoneyAccountsScreen(),
          ),
          shellPage(
            path: '/lending',
            builder: (_, _) => RequiresAccount(
              title: tr('nav_lending'),
              child: LendingScreen(),
            ),
          ),
          shellPage(
            path: '/planning',
            builder: (_, _) => RequiresAccount(
              title: tr('nav_budgets'),
              child: PlanningScreen(),
            ),
          ),
          shellPage(
            path: '/recurring',
            builder: (_, _) => RequiresAccount(
              title: tr('nav_recurring'),
              child: RecurringScreen(),
            ),
          ),
          shellPage(
            path: '/ledger',
            builder: (_, state) {
              final params = _voiceParams(state);
              return LedgerScreen(
                draftName: params?['draftName'] as String?,
                supplier: params?['supplier'] == true,
              );
            },
          ),
          shellPage(
            path: '/duplicates',
            builder: (_, _) => const DuplicateReviewScreen(),
          ),
          shellPage(
            path: '/ledger-activity',
            builder: (_, _) => const LedgerActivityScreen(),
          ),
          shellPage(path: '/sign-up', builder: (_, _) => const SignUpScreen()),
          shellPage(
            path: '/credit-manager',
            builder: (_, _) => const PersonalCreditScreen(),
          ),
          shellPage(
            path: '/ledger/:id',
            builder: (_, s) => LedgerAccountScreen(id: s.pathParameters['id']!),
          ),
          shellPage(path: '/entries', builder: (_, _) => const EntriesScreen()),
          shellPage(
            path: '/quick-add',
            builder: (_, _) => const QuickAddScreen(),
          ),
          shellPage(
            path: '/voice',
            builder: (_, _) => const VoiceWidgetScreen(),
          ),
          shellPage(
            path: '/monthly-review',
            builder: (_, _) => const MonthlyReviewScreen(),
          ),
          shellPage(
            path: '/purchases',
            builder: (_, _) => LiveHost(Desk.stock, const PurchasesScreen()),
          ),
          shellPage(path: '/money', builder: (_, _) => const MoneyHubScreen()),
          shellPage(
            path: '/reminders',
            builder: (_, state) => RemindersScreen(
              draftName: _voiceParams(state)?['draftName'] as String?,
            ),
          ),
          shellPage(
            path: '/birthdays',
            builder: (_, state) => BirthdaysScreen(
              draftName: _voiceParams(state)?['draftName'] as String?,
            ),
          ),
          shellPage(path: '/plans', builder: (_, _) => const PlansScreen()),
          shellPage(path: '/report', builder: (_, _) => const ReportScreen()),
          shellPage(
            path: '/documents',
            builder: (_, _) => const DocumentsScreen(),
          ),
          shellPage(path: '/qr', builder: (_, _) => const QrHubScreen()),
          shellPage(path: '/sip', builder: (_, _) => const SipScreen()),
          shellPage(
            path: '/qr/invites',
            builder: (_, _) => const InvitationListScreen(),
          ),
          shellPage(
            path: '/qr/invites/:id',
            builder: (_, s) =>
                InvitationDetailScreen(id: s.pathParameters['id']!),
          ),
          shellPage(
            path: '/qr/guests/:id',
            builder: (_, s) =>
                GuestListScreen(eventId: s.pathParameters['id']!),
          ),
          shellPage(path: '/qr/scan', builder: (_, _) => const ScanScreen()),
          shellPage(
            path: '/qr/scan/:id',
            builder: (_, s) => ScanScreen(eventId: s.pathParameters['id']!),
          ),
          shellPage(
            path: '/qr/location',
            builder: (_, _) => const LocationQrScreen(),
          ),
          shellPage(path: '/qr/make', builder: (_, _) => const MakeQrScreen()),
          shellPage(
            path: '/loans',
            builder: (_, _) => const LoanTrackerScreen(),
          ),
          shellPage(
            path: '/loans/:id',
            builder: (_, s) => LoanDetailScreen(id: s.pathParameters['id']!),
          ),
          shellPage(
            path: '/property',
            builder: (_, _) => LiveHost(Desk.rooms, const PropertiesScreen()),
          ),
          shellPage(
            path: '/rent-due',
            builder: (_, _) => LiveHost(Desk.rooms, const RentDueScreen()),
          ),
          shellPage(
            path: '/property/:id',
            builder: (_, s) => LiveHost(
              Desk.rooms,
              PropertyDashboardScreen(
                id: s.pathParameters['id']!,
                initialRoomId: s.uri.queryParameters['room'],
                admit: s.uri.queryParameters['admit'] == '1',
              ),
            ),
          ),
          shellPage(
            path: '/notifications',
            builder: (_, _) => _form(const NotificationCenterScreen()),
          ),
          shellPage(
            path: '/owner-account',
            builder: (_, _) => const OwnerAccountScreen(),
          ),
          shellPage(
            path: '/property/:id/hub',
            builder: (_, s) => HostelHubScreen(id: s.pathParameters['id']!),
          ),
          shellPage(
            path: '/property/:id/complaints',
            builder: (_, s) => ComplaintsScreen(id: s.pathParameters['id']!),
          ),
          shellPage(
            path: '/property/:id/feedback',
            builder: (_, s) => FeedbackScreen(id: s.pathParameters['id']!),
          ),
          shellPage(
            path: '/person/:id',
            builder: (_, s) =>
                LiveHost(Desk.rooms, PersonScreen(id: s.pathParameters['id']!)),
          ),
          shellPage(
            path: '/saved-cards',
            builder: (_, _) => const SavedCardsScreen(),
          ),
          shellPage(
            path: '/backup',
            builder: (_, _) => _form(const BackupScreen()),
          ),
          shellPage(path: '/vault', builder: (_, _) => const VaultScreen()),
          shellPage(
            path: '/vault-hub',
            builder: (_, _) => const VaultHubScreen(),
          ),
          shellPage(path: '/services', builder: (_, _) => const ServicesPage()),
          shellPage(path: '/tools', builder: (_, _) => const ToolsScreen()),
          shellPage(
            path: '/tools/emi',
            builder: (_, s) =>
                _form(LoanCalculatorScreen(initialParams: _voiceParams(s))),
          ),
          shellPage(
            path: '/tools/interest',
            builder: (_, s) =>
                _form(InterestCalculatorScreen(initialParams: _voiceParams(s))),
          ),
          shellPage(
            path: '/tools/gst',
            builder: (_, s) =>
                _form(GstCalculatorScreen(initialParams: _voiceParams(s))),
          ),
          shellPage(
            path: '/tools/tax',
            builder: (_, _) => _form(const IncomeTaxScreen()),
          ),
          shellPage(
            path: '/market',
            builder: (_, _) => _form(const LiveMarketScreen()),
          ),
          shellPage(
            path: '/tools/calculator',
            builder: (_, s) =>
                _form(CalculatorScreen(initialParams: _voiceParams(s))),
          ),
          shellPage(
            path: '/tools/split',
            builder: (_, s) =>
                _form(SplitCalculatorScreen(initialParams: _voiceParams(s))),
          ),
          shellPage(
            path: '/farm',
            builder: (_, _) => _form(const FarmHomeScreen()),
          ),
          shellPage(
            path: '/farm/manage',
            builder: (_, _) => _form(const FarmHomeScreen(initialIndex: 2)),
          ),
          shellPage(
            path: '/farm/labour',
            builder: (_, _) => _form(const FarmHomeScreen(initialIndex: 1)),
          ),
          shellPage(
            path: '/tools/health',
            builder: (_, _) => _form(const HealthScreen()),
          ),
          shellPage(
            path: '/tools/age',
            builder: (_, s) =>
                _form(AgeCalculatorScreen(initialParams: _voiceParams(s))),
          ),
          shellPage(
            path: '/tools/time',
            builder: (_, _) => _form(const TimeCalculatorScreen()),
          ),
          shellPage(
            path: '/tools/currency',
            builder: (_, _) => _form(const CurrencyConverterScreen()),
          ),
          shellPage(
            path: '/tools/units',
            builder: (_, _) => _form(const UnitConverterScreen()),
          ),
          shellPage(
            path: '/tools/calendar',
            builder: (_, _) => _form(const PanchangCalendarScreen()),
          ),
          shellPage(
            path: '/tools/clocks',
            builder: (_, _) => _form(const WorldClocksScreen()),
          ),
          shellPage(
            path: '/tools/rent',
            builder: (_, s) =>
                _form(RentCalculatorScreen(initialParams: _voiceParams(s))),
          ),
          shellPage(
            path: '/settings',
            builder: (_, _) => _form(const SettingsScreen()),
          ),
          shellPage(
            path: '/profile',
            builder: (_, _) => _form(const SetupScreen(editing: true)),
          ),
        ],
      ),
    ],
  );
});

/// The first page. Waits for the saved profile, then goes to the setup page (first open) or to Home.
class _Splash extends ConsumerWidget {
  const _Splash();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final online = !ApiConfig.offline;
    if (profile.loaded) {
      final target = (!online && profile.profile == null && !profile.failed)
          ? '/setup'
          : '/home';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go(target);
      });
    }
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
