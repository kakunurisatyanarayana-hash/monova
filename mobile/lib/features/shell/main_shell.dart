import '../../core/workspace.dart';

import '../../core/record_book.dart';
import 'package:material_ui/material_ui.dart';

import '../services/services_screen.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/i18n.dart';
import '../../core/profile_store.dart';
import '../../core/ui/profile_avatar.dart';
import 'quick_prefs.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../state/providers.dart';
import '../entries/entries_screens.dart';
import 'quick_add_sheet.dart';
import '../voice/voice_sheet.dart';

/// Phones show Home, the main workspace action, Add, Reminders and Settings.
/// Wide screens (web and desktop) get a left sidebar with grouped sections and a slim top bar,
/// the same layout most web applications use.
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.child});

  final Widget child;

  static bool _matches(String location, String route) =>
      location == route || location.startsWith('$route/');

  static List<_SidebarSection> _sectionsFor(Workspace role) {
    final shortcuts = role.destinations;
    final paths = {for (final item in shortcuts) item.$3};
    return [
      if (shortcuts.isNotEmpty)
        _SidebarSection(role.text, [
          for (final item in shortcuts) _SidebarItem(item.$1, item.$2, item.$3),
        ]),
      for (final section in _sidebarSections)
        if (section.items.any((item) => !paths.contains(item.route)))
          _SidebarSection(section.title, [
            for (final item in section.items)
              if (!paths.contains(item.route)) item,
          ]),
    ];
  }

  static const _tabs = ['/home', '/money', '/reminders', '/settings'];
  static const _wideBreakpoint = 900.0;
  static const _sidebarWidth = 248.0;

  // The menu keeps only what is built and used. Everything else is reached from All services.
  static List<_SidebarSection> get _sidebarSections => <_SidebarSection>[
    _SidebarSection(tr('section_overview'), [
      _SidebarItem(tr('shell_dashboard'), Icons.home_rounded, '/home'),
      _SidebarItem(
        tr('money_income_spending'),
        Icons.swap_vert_rounded,
        '/entries',
      ),
      _SidebarItem(
        tr('shell_history'),
        Icons.bar_chart_rounded,
        '/monthly-review',
      ),
      _SidebarItem(tr('shell_reports'), Icons.insights_rounded, '/report'),
      _SidebarItem(
        tr('shell_accounts_balances'),
        Icons.account_balance_rounded,
        '/accounts',
      ),
    ]),
    _SidebarSection(tr('shell_sec_people'), [
      _SidebarItem(tr('ux_people'), Icons.menu_book_rounded, '/ledger'),
      _SidebarItem(
        tr('shell_credit_manager'),
        Icons.account_balance_wallet_rounded,
        '/credit-manager',
      ),
      _SidebarItem(tr('shell_split'), Icons.call_split_rounded, '/tools/split'),
    ]),
    _SidebarSection(tr('shell_sec_safe'), [
      _SidebarItem(
        tr('reminders_title'),
        Icons.notifications_active_outlined,
        '/reminders',
      ),
      _SidebarItem(
        tr('nav_all_services'),
        Icons.grid_view_rounded,
        '/services',
      ),
      _SidebarItem(tr('shell_vault'), Icons.lock_rounded, '/vault-hub'),
    ]),
  ];

  /// Section and label of the menu entry that matches [location], e.g. (tr('section_money'), tr('nav_credit_cards')).
  static ({String section, String label})? _currentPage(
    String location,
    Workspace role,
  ) {
    for (final section in _sectionsFor(role)) {
      for (final item in section.items) {
        if (_matches(location, item.route)) {
          return (section: section.title, label: item.label);
        }
      }
    }
    if (location.startsWith('/settings')) {
      return (section: tr('shell_sec_account'), label: tr('nav_settings'));
    }
    for (final section in allServiceSections) {
      for (final item in section.items) {
        if (item.route == location && item.available(ApiConfig.offline)) {
          return (section: section.title, label: item.title);
        }
      }
    }
    return null;
  }

  void _onAdd(BuildContext context, bool signedIn) {
    FormSheet.show<VoidCallback>(
      context,
      title: tr('add_options_title'),
      child: _AddChooser(
        onSpending: () => showLocalMoneyEntry(context, income: false),
        onIncome: () => showLocalMoneyEntry(context, income: true),
        onAccountEntry: signedIn ? () => showQuickAdd(context) : null,
      ),
    ).then((action) {
      if (context.mounted) action?.call();
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final signedIn = session.isSignedIn && RecordBook.current == RecordBook.original;
    final role =
        ref.watch(workspaceProvider).asData?.value ?? Workspace.personal;
    // A pushed screen can leave the shell URI pointing to the page below it.
    final delegate = GoRouter.of(context).routerDelegate;
    return ListenableBuilder(
      listenable: delegate,
      builder: (context, _) {
        final stack = delegate.currentConfiguration;
        final location = stack.isEmpty ? '' : stack.last.matchedLocation;
        return _layout(context, signedIn, role, location);
      },
    );
  }

  Widget _layout(
    BuildContext context,
    bool signedIn,
    Workspace role,
    String location,
  ) {
    final shortcuts = role.destinations;
    final tabs = shortcuts.isEmpty
        ? _tabs
        : ['/home', shortcuts.first.$3, '/reminders', '/settings'];
    final tab = tabs.indexWhere((route) => _matches(location, route));
    final wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;

    if (wide) {
      return Scaffold(
        backgroundColor: context.monova.base,
        body: Row(
          children: [
            _Sidebar(
              role: role,
              width: _sidebarWidth,
              location: location,
              signedIn: signedIn,
              offline: ApiConfig.offline,
              onAdd: () => _onAdd(context, signedIn),
            ),
            VerticalDivider(width: 1, color: context.monova.border),
            Expanded(
              child: SafeArea(
                left: false,
                bottom: false,
                child: Column(
                  children: [
                    _TopBar(
                      page: _currentPage(location, role),
                      onAdd: () => _onAdd(context, signedIn),
                    ),
                    Expanded(child: child),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final c = context.monova;
    final index = tab;
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: c.base,
      body: Column(
        children: [
          const _PhoneTopBar(),
          Expanded(
            child: Builder(
              builder: (bodyContext) => MediaQuery.removePadding(
                context: bodyContext,
                removeTop: true,
                child: child,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: typing
          ? null
          : SafeArea(
              top: false,
              // A fixed height is essential: without it the Row's Expanded children fill the whole screen and push the page body to zero height.
              child: SizedBox(
                height:
                    58.0 +
                    MediaQuery.textScalerOf(context).scale(28).clamp(28, 70),
                child: Container(
                  decoration: BoxDecoration(
                    color: c.raised,
                    border: Border(top: BorderSide(color: c.border)),
                  ),
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _NavItem(
                        icon: Icons.home_rounded,
                        label: tr('nav_home'),
                        selected: index == 0,
                        onTap: () => context.go('/home'),
                      ),
                      _NavItem(
                        icon: shortcuts.isEmpty
                            ? Icons.account_balance_wallet_rounded
                            : shortcuts.first.$2,
                        label: shortcuts.isEmpty
                            ? tr('nav_money')
                            : shortcuts.first.$1,
                        selected: index == 1,
                        onTap: () => context.go(tabs[1]),
                      ),
                      Expanded(
                        child: Center(
                          child: IconButton.filled(
                            tooltip: tr('nav_add'),
                            onPressed: () => _onAdd(context, signedIn),
                            style: IconButton.styleFrom(
                              backgroundColor: c.accentStart,
                              foregroundColor: c.onAccent,
                              fixedSize: const Size.square(56),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 32),
                          ),
                        ),
                      ),
                      _NavItem(
                        icon: Icons.notifications_active_outlined,
                        label: tr('reminders_title'),
                        selected: index == 2,
                        onTap: () => context.go(tabs[2]),
                      ),
                      _NavItem(
                        icon: Icons.settings_outlined,
                        label: tr('nav_settings'),
                        selected: index == 3,
                        onTap: () => context.go('/settings'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _AddChooser extends StatelessWidget {
  const _AddChooser({
    required this.onSpending,
    required this.onIncome,
    this.onAccountEntry,
  });

  final VoidCallback onSpending;
  final VoidCallback onIncome;
  final VoidCallback? onAccountEntry;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final options = [
      (
        icon: Icons.folder_open_rounded,
        title: tr('shell_doc_receipt'),
        subtitle: tr('shell_doc_receipt_sub'),
        route: '/documents',
      ),
      (
        icon: Icons.notifications_active_rounded,
        title: tr('shell_reminder'),
        subtitle: tr('shell_reminder_sub'),
        route: '/reminders',
      ),
      (
        icon: Icons.trending_up_rounded,
        title: tr('shell_sip'),
        subtitle: tr('shell_sip_sub'),
        route: '/sip',
      ),
      (
        icon: Icons.receipt_long_rounded,
        title: tr('shell_purchase'),
        subtitle: tr('shell_purchase_sub'),
        route: '/purchases',
      ),
      (
        icon: Icons.apartment_rounded,
        title: tr('shell_property_pay'),
        subtitle: tr('shell_property_pay_sub'),
        route: '/property',
      ),
      (
        icon: Icons.menu_book_rounded,
        title: tr('shell_credit_entry'),
        subtitle: tr('shell_credit_entry_sub'),
        route: '/ledger',
      ),
      (
        icon: Icons.credit_card_rounded,
        title: tr('shell_card'),
        subtitle: tr('shell_card_sub'),
        route: '/saved-cards',
      ),
      (
        icon: Icons.lock_rounded,
        title: tr('shell_pw_note'),
        subtitle: tr('shell_pw_note_sub'),
        route: '/vault',
      ),
      (
        icon: Icons.backup_rounded,
        title: tr('shell_backup'),
        subtitle: tr('shell_backup_sub'),
        route: '/backup',
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(onSpending),
              icon: const Icon(Icons.north_east_rounded),
              label: Text(tr('shell_record_spending')),
            ),
            FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context).pop(onIncome),
              icon: const Icon(Icons.south_west_rounded),
              label: Text(tr('shell_record_income')),
            ),
            if (onAccountEntry != null)
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop(onAccountEntry),
                icon: const Icon(Icons.account_balance_wallet_outlined),
                label: Text(tr('shell_account_entry')),
              ),
          ],
        ),
        const SizedBox(height: 16),
        for (final o in options) ...[
          MonovaCard(
            padding: const EdgeInsets.all(14),
            onTap: () {
              // Read the router before closing the sheet, because the sheet's context is gone after the pop.
              final router = GoRouter.of(context);
              Navigator.of(context).pop();
              router.push(o.route);
            },
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: c.aurora,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(o.icon, color: c.onAccent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        o.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        o.subtitle,
                        style: TextStyle(color: c.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.muted),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _SidebarSection {
  const _SidebarSection(this.title, this.items);

  final String title;
  final List<_SidebarItem> items;
}

class _SidebarItem {
  const _SidebarItem(this.label, this.icon, this.route);

  final String label;
  final IconData icon;
  final String route;
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.role,
    required this.width,
    required this.location,
    required this.signedIn,
    required this.offline,
    required this.onAdd,
  });

  final Workspace role;
  final double width;
  final String location;
  final bool signedIn;
  final bool offline;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return SizedBox(
      width: width,
      child: ColoredBox(
        color: c.raised,
        child: SafeArea(
          right: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        gradient: c.aurora,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.account_balance_wallet_rounded,
                        color: c.onAccent,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: ShaderMask(
                          shaderCallback: (r) => c.aurora.createShader(r),
                          child: const Text(
                            'MONOVA',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final section in MainShell._sectionsFor(role)) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 16, 12, 6),
                        child: Text(
                          section.title.toUpperCase(),
                          style: TextStyle(
                            color: c.muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                      for (final item in section.items)
                        _SidebarTile(
                          item: item,
                          selected: MainShell._matches(location, item.route),
                        ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SidebarTile(
                      item: _SidebarItem(
                        tr('nav_settings'),
                        Icons.settings_rounded,
                        '/settings',
                      ),
                      selected: location.startsWith('/settings'),
                    ),
                    if (!signedIn && !offline)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: FilledButton(
                          onPressed: () => context.go('/auth'),
                          child: Text(tr('sign_in')),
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

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({required this.item, required this.selected});

  final _SidebarItem item;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final color = selected ? c.accentStart : c.ink;
    // The full label also shows as a tooltip on hover, so a clipped or icon-only menu still names each page.
    return Tooltip(
      message: item.label,
      waitDuration: const Duration(milliseconds: 400),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Material(
          color: selected
              ? c.accentStart.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              if (GoRouter.of(context)
                      .routerDelegate
                      .currentConfiguration
                      .last
                      .matchedLocation !=
                  item.route) {
                context.go(item.route);
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  Icon(
                    item.icon,
                    size: 19,
                    color: selected ? c.accentStart : c.muted,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.label,
                      style: TextStyle(
                        color: color,
                        fontSize: 14,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Slim bar above the page content: the main action is always one click away.
/// The header on phones: profile, settings, language and theme are one tap away on every page.
class _PhoneTopBar extends ConsumerWidget {
  const _PhoneTopBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.monova;
    final profile = ref.watch(profileProvider).profile;
    return SafeArea(
      bottom: false,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: c.raised,
          border: Border(bottom: BorderSide(color: c.border)),
        ),
        child: Row(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, bounds) {
                  if (bounds.maxWidth < 58) {
                    return const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Icon(
                        Icons.account_balance_wallet_outlined,
                        semanticLabel: 'MONOVA',
                      ),
                    );
                  }
                  return FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      'MONOVA',
                      style: TextStyle(
                        color: c.ink,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  );
                },
              ),
            ),
            // Settings stays in the bottom bar, so the header keeps room for calendar and clock.
            IconButton(
              tooltip: tr('shell_hindu_calendar'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.calendar_month_outlined),
              onPressed: () => context.push('/tools/calendar'),
            ),
            IconButton(
              tooltip: tr('shell_world_clocks'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.access_time_rounded),
              onPressed: () => context.push('/tools/clocks'),
            ),
            IconButton(
              tooltip: tr('shell_speak_entry'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.mic_rounded),
              onPressed: () => showVoiceSheet(context),
            ),
            const SizedBox(width: 4),
            const LanguageMenuButton(compact: true),
            const SizedBox(width: 4),
            const ThemeMenuButton(compact: true),
            const SizedBox(width: 4),
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => context.push('/profile'),
              child: Tooltip(
                message: tr('shell_your_profile'),
                child: ProfileAvatar(
                  name: profile?.name ?? '',
                  photo: profile?.photo ?? '',
                  radius: 15,
                ),
              ),
            ),
            // One small menu after the profile: the features most used from Home.
            PopupMenuButton<String>(
              tooltip: tr('shell_quick_links'),
              padding: EdgeInsets.zero,
              child: const SizedBox.square(
                dimension: 40,
                child: Icon(Icons.apps_rounded, size: 20),
              ),
              onSelected: (route) => context.push(route),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: '/services',
                  child: Text(tr('nav_all_services')),
                ),
                PopupMenuItem(
                  value: '/reminders',
                  child: Text(tr('reminders_title')),
                ),
                PopupMenuItem(
                  value: '/tools/calendar',
                  child: Text(tr('shell_hindu_calendar')),
                ),
                PopupMenuItem(
                  value: '/tools/clocks',
                  child: Text(tr('shell_world_clocks')),
                ),
                PopupMenuItem(value: '/ledger', child: Text(tr('ux_people'))),
                PopupMenuItem(
                  value: '/credit-manager',
                  child: Text(tr('shell_credit_manager')),
                ),
                PopupMenuItem(
                  value: '/vault-hub',
                  child: Text(tr('shell_vault')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.page, required this.onAdd});

  final ({String section, String label})? page;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final title = page?.label ?? tr('nav_home');
    final compact =
        MediaQuery.sizeOf(context).width - MainShell._sidebarWidth <
        MediaQuery.textScalerOf(context).scale(1040);
    final trail = page == null
        ? 'MONOVA'
        : 'MONOVA / ${page!.section} / $title';
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: c.raised,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          // Always one click back to the dashboard from any page.
          IconButton(
            tooltip: tr('shell_dashboard'),
            icon: const Icon(Icons.home_rounded),
            onPressed: () => context.go('/home'),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: MonovaPageTitle(
              compact ? title : trail,
              style: TextStyle(color: c.muted, fontSize: 13),
            ),
          ),
          // Language and theme are one tap away on every page, like a web app's header controls.
          IconButton(
            tooltip: tr('shell_hindu_calendar'),
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => context.push('/tools/calendar'),
          ),
          IconButton(
            tooltip: tr('shell_world_clocks'),
            icon: const Icon(Icons.access_time_rounded),
            onPressed: () => context.push('/tools/clocks'),
          ),
          IconButton(
            tooltip: tr('shell_speak_entry'),
            icon: const Icon(Icons.mic_rounded),
            onPressed: () => showVoiceSheet(context),
          ),
          const SizedBox(width: 4),
          LanguageMenuButton(compact: compact),
          const SizedBox(width: 8),
          ThemeMenuButton(compact: compact),
          const SizedBox(width: 12),
          if (compact)
            IconButton.filled(
              onPressed: onAdd,
              tooltip: tr('add_entry'),
              icon: const Icon(Icons.add_rounded),
            )
          else
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(tr('add_entry')),
            ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final color = selected ? c.accentStart : c.muted;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.max,
            children: [
              Semantics(
                selected: selected,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? c.accentStart.withValues(alpha: 0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: color),
                ),
              ),
              const SizedBox(height: 2),
              Flexible(
                child: Tooltip(
                  message: label,
                  excludeFromSemantics: true,
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      return FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: bounds.maxWidth,
                          ),
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: color,
                              height: 1.2,
                              fontSize: 11,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
