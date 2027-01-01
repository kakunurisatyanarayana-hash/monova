import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/business/business_profile.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// One entry on the Services menu.
/// A route means the feature is in this build. [needsOnline] marks features that need an account, which the offline build does not have.
/// No route means the feature is planned; [note] says what it needs first.
class ServiceItem {
  const ServiceItem({
    required this.title,
    required this.icon,
    this.route,
    this.note,
    this.needsOnline = false,
  });

  final String title;
  final IconData icon;
  final String? route;
  final String? note;
  final bool needsOnline;

  bool available(bool offline) => route != null && (!needsOnline || !offline);
}

class ServiceSection {
  const ServiceSection(this.title, this.items, {this.subtitle});

  final String title;
  final String? subtitle;
  final List<ServiceItem> items;
}

// Built on each read (not const) so the labels follow the chosen language.
List<ServiceSection> get _sections => _buildSections(tr);

List<ServiceSection> _buildSections(String Function(String) tr) => [
  ServiceSection(
    tr('ledger_svc_sec_property'),
    subtitle: tr('ledger_svc_sec_property_sub'),
    [
      ServiceItem(
        title: tr('ledger_svc_sec_property'),
        icon: Icons.apartment_rounded,
        route: '/property',
      ),
    ],
  ),
  ServiceSection(tr('desk_title'), [
    ServiceItem(
      title: tr('staff_title'),
      icon: Icons.badge_outlined,
      route: '/staff',
    ),
    ServiceItem(
      title: tr('desk_stock'),
      icon: Icons.inventory_2_outlined,
      route: '/register',
    ),
    ServiceItem(
      title: tr('desk_fees'),
      icon: Icons.school_outlined,
      route: '/register?desk=fees',
    ),
    ServiceItem(
      title: tr('desk_tables'),
      icon: Icons.restaurant_outlined,
      route: '/register?desk=tables',
    ),
    ServiceItem(
      title: tr('desk_rooms'),
      icon: Icons.bed_outlined,
      route: '/register?desk=rooms',
    ),
  ]),
  ServiceSection(
    tr('trade_hotel'),
    subtitle:
        "${tr('trade_billing')} · ${tr('trade_tables')} · ${tr('trade_daily')}",
    [
      ServiceItem(
        title: tr('trade_billing'),
        icon: Icons.receipt_long_outlined,
        route: '/billing',
      ),
      ServiceItem(
        title: tr('trade_menu'),
        icon: Icons.restaurant_menu,
        route: '/menu',
      ),
      ServiceItem(
        title: tr('trade_tables'),
        icon: Icons.table_restaurant_outlined,
        route: '/tables',
      ),
    ],
  ),
  ServiceSection(
    tr('fee_title_plans'),
    subtitle:
        "${tr('fee_students')} · ${tr('fee_fees')} · ${tr('fee_payments')} · ${tr('actv_refunds')}",
    [
      ServiceItem(
        title: tr('fee_title_plans'),
        icon: Icons.school_outlined,
        route: '/fees',
      ),
    ],
  ),
  ServiceSection(tr('ledger_svc_sec_qr'), subtitle: tr('ledger_svc_qr_sub'), [
    ServiceItem(
      title: tr('ledger_svc_sec_qr'),
      icon: Icons.qr_code_2_rounded,
      route: '/qr',
    ),
  ]),
  ServiceSection(
    tr('nav_calculators'),
    subtitle: tr('ledger_svc_sec_calc_sub'),
    [
      ServiceItem(
        title: tr('ledger_svc_calc_emi'),
        icon: Icons.account_balance_rounded,
        route: '/tools/emi',
      ),
      ServiceItem(
        title: tr('ledger_svc_calc_interest'),
        icon: Icons.percent_rounded,
        route: '/tools/interest',
      ),
      ServiceItem(
        title: tr('ledger_svc_calc_gst'),
        icon: Icons.receipt_long_rounded,
        route: '/tools/gst',
      ),
      ServiceItem(
        title: tr('ledger_svc_calc_tax'),
        icon: Icons.request_quote_rounded,
        route: '/tools/tax',
      ),
      ServiceItem(
        title: tr('ledger_svc_calc_sci'),
        icon: Icons.calculate_outlined,
        route: '/tools/calculator',
      ),
      ServiceItem(
        title: tr('ledger_svc_calc_age'),
        icon: Icons.cake_rounded,
        route: '/tools/age',
      ),
      ServiceItem(
        title: tr('ledger_svc_calc_time'),
        icon: Icons.timer_outlined,
        route: '/tools/time',
      ),
      ServiceItem(
        title: tr('ledger_svc_calc_currency'),
        icon: Icons.currency_exchange_rounded,
        route: '/tools/currency',
      ),
      ServiceItem(
        title: tr('ledger_svc_calc_units'),
        icon: Icons.straighten_rounded,
        route: '/tools/units',
      ),
      ServiceItem(
        title: tr('shell_hindu_calendar'),
        icon: Icons.calendar_month_rounded,
        route: '/tools/calendar',
      ),
      ServiceItem(
        title: tr('shell_world_clocks'),
        icon: Icons.access_time_filled_rounded,
        route: '/tools/clocks',
      ),
      ServiceItem(
        title: tr('ledger_svc_calc_rent'),
        icon: Icons.house_rounded,
        route: '/tools/rent',
      ),
    ],
  ),
  ServiceSection(
    tr('ledger_svc_market'),
    subtitle: tr('ledger_svc_market_sub'),
    [
      ServiceItem(
        title: tr('ledger_svc_gold'),
        icon: Icons.show_chart_rounded,
        route: '/market',
      ),
    ],
  ),
  ServiceSection(
    tr('ledger_svc_split_sec'),
    subtitle: tr('ledger_svc_split_sub'),
    [
      ServiceItem(
        title: tr('ledger_svc_split_bill'),
        icon: Icons.call_split_rounded,
        route: '/tools/split',
      ),
      ServiceItem(
        title: tr('ledger_svc_groups'),
        icon: Icons.groups_rounded,
        route: '/groups',
      ),
    ],
  ),
  ServiceSection(tr('ledger_svc_rem_sec'), subtitle: tr('ledger_svc_rem_sub'), [
    ServiceItem(
      title: tr('ledger_svc_reminders'),
      icon: Icons.notifications_active_rounded,
      route: '/reminders',
    ),
    ServiceItem(
      title: tr('ledger_svc_notifs'),
      icon: Icons.notifications_rounded,
      route: '/notifications',
    ),
    ServiceItem(
      title: tr('ledger_svc_plans'),
      icon: Icons.event_repeat_rounded,
      route: '/plans',
    ),
    ServiceItem(
      title: tr('ledger_svc_sip'),
      icon: Icons.trending_up_rounded,
      route: '/sip',
    ),
  ]),
  ServiceSection(tr('section_overview'), [
    ServiceItem(
      title: tr('shell_history'),
      icon: Icons.history,
      route: '/monthly-review',
    ),
    ServiceItem(
      title: tr('shell_reports'),
      icon: Icons.insights_rounded,
      route: '/report',
    ),
    ServiceItem(
      title: tr('shell_doc_receipt'),
      icon: Icons.description_outlined,
      route: '/documents',
    ),
  ]),
  ServiceSection(tr('nav_money'), [
    ServiceItem(
      title: tr('ux_people'),
      icon: Icons.menu_book_rounded,
      route: '/ledger',
    ),
    ServiceItem(
      title: tr('ledger_svc_income_spend'),
      icon: Icons.swap_vert_rounded,
      route: '/entries',
    ),
    ServiceItem(
      title: tr('ledger_svc_lending'),
      icon: Icons.handshake_rounded,
      route: '/lending',
      needsOnline: true,
    ),
    ServiceItem(
      title: tr('shell_credit_manager'),
      icon: Icons.account_balance_wallet_outlined,
      route: '/credit-manager',
    ),
    ServiceItem(
      title: tr('money_loans'),
      icon: Icons.directions_car_rounded,
      route: '/loans',
    ),
    ServiceItem(
      title: tr('nav_credit_cards'),
      icon: Icons.credit_card_rounded,
      route: '/cards',
    ),
  ]),
  ServiceSection(
    tr('ledger_svc_cards_sec'),
    subtitle: tr('ledger_svc_cards_sub'),
    [
      ServiceItem(
        title: tr('nav_saved_cards'),
        icon: Icons.credit_card_outlined,
        route: '/saved-cards',
      ),
      ServiceItem(
        title: tr('nav_vault'),
        icon: Icons.lock_rounded,
        route: '/vault',
      ),
      ServiceItem(
        title: tr('nav_accounts'),
        icon: Icons.account_balance_wallet_rounded,
        route: '/accounts',
      ),
      ServiceItem(
        title: tr('nav_insights'),
        icon: Icons.insights_rounded,
        route: '/insights',
        needsOnline: true,
      ),
    ],
  ),
  ServiceSection(
    tr('ledger_svc_data_sec'),
    subtitle: tr('ledger_svc_data_sub'),
    [
      ServiceItem(
        title: tr('nav_backup'),
        icon: Icons.backup_rounded,
        route: '/backup',
      ),
      ServiceItem(
        title: tr('review_duplicates'),
        icon: Icons.find_in_page_outlined,
        route: '/duplicates',
      ),
      ServiceItem(
        title: tr('ledger_svc_owner'),
        icon: Icons.cloud_sync_rounded,
        route: '/owner-account',
      ),
      ServiceItem(
        title: tr('ledger_svc_pin'),
        icon: Icons.lock_outline_rounded,
        route: '/settings',
      ),
      ServiceItem(
        title: tr('ledger_purchases_title'),
        icon: Icons.verified_user_outlined,
        route: '/purchases',
      ),
    ],
  ),
  ServiceSection(tr('farm_title'), [
    ServiceItem(
      title: tr('farm_title'),
      icon: Icons.agriculture_outlined,
      route: '/farm',
    ),
  ]),
  ServiceSection(tr('health_title'), [
    ServiceItem(
      title: tr('health_title'),
      icon: Icons.favorite_outline,
      route: '/tools/health',
    ),
  ]),
  ServiceSection(tr('ledger_svc_soon'), subtitle: tr('ledger_svc_soon_sub'), [
    ServiceItem(
      title: tr('ledger_svc_recharge'),
      icon: Icons.smartphone_rounded,
      note: tr('ledger_svc_note_partner'),
    ),
    ServiceItem(
      title: tr('ledger_svc_dth'),
      icon: Icons.tv_rounded,
      note: tr('ledger_svc_note_partner'),
    ),
    ServiceItem(
      title: tr('ledger_svc_utility'),
      icon: Icons.bolt_rounded,
      note: tr('ledger_svc_note_bbps'),
    ),
    ServiceItem(
      title: tr('ledger_svc_bank_sync'),
      icon: Icons.sync_rounded,
      note: tr('ledger_svc_note_aa'),
    ),
    ServiceItem(
      title: tr('ledger_svc_import'),
      icon: Icons.upload_file_rounded,
      note: tr('ledger_svc_note_import'),
    ),
    ServiceItem(
      title: tr('ledger_svc_email'),
      icon: Icons.mail_outline_rounded,
      note: tr('ledger_svc_note_email'),
    ),
    ServiceItem(
      title: tr('ledger_svc_invest'),
      icon: Icons.trending_up_rounded,
      note: tr('ledger_svc_note_invest'),
    ),
  ]),
];

// Index once, on the first search. A query can use a different language
// from the device, while the visible labels stay in the selected language.
final _serviceLabels = _indexServiceLabels();

Map<String, Set<String>> _indexServiceLabels() {
  final labels = <String, Set<String>>{};
  for (final language in AppLang.values) {
    for (final section in _buildSections(
      (key) => translatedLabel(key, language),
    )) {
      for (final item in section.items) {
        final route = item.route;
        if (route == null) continue;
        final index = labels[route] ??= <String>{};
        index.addAll([
          item.title.toLowerCase(),
          section.title.toLowerCase(),
          if (section.subtitle != null) section.subtitle!.toLowerCase(),
        ]);
        // Index actions in every supported language, not only the screen title.
        final actions = switch (route) {
          '/staff' => const [
            'staff_leave',
            'staff_paid',
            'staff_unpaid',
            'staff_base',
            'staff_adjust',
            'staff_cut',
            'staff_add',
            'staff_dept',
            'staff_code',
            'tax_company',
            'pay_self',
            'pay_law',
            'tax_total',
            'biz_request',
          ],
          '/billing' || '/tables' => const [
            'trade_extras',
            'trade_ac',
            'staff_move',
            'staff_seats',
            'trade_guests',
            'trade_daily',
            'fin_gst_price_incl',
          ],
          '/fees' => const [
            'fee_add_type',
            'fee_add_schedule',
            'fee_add_student',
            'fee_record_payment',
            'fee_group_class',
            'fee_group_route',
            'fee_group_block',
          ],
          '/register' ||
          '/register?desk=fees' ||
          '/register?desk=tables' ||
          '/register?desk=rooms' => const ['desk_team', 'live_title'],
          _ => const <String>[],
        };
        for (final key in actions) {
          index.add(translatedLabel(key, language).toLowerCase());
        }
        if (route == '/staff') {
          index.addAll([
            'salary',
            'teacher',
            'pay slip',
            'payslip',
            'tds',
            'epf',
            'esi',
            'professional tax',
            'payroll',
            'employee leave',
          ]);
        }
        if (route == '/fees') {
          index.addAll([
            'tuition',
            'college',
            'academy',
            'admission',
            'course',
            'semester',
          ]);
          for (final key in ['bp_org', 'trade_schoolFees', 'fee_student']) {
            index.add(translatedLabel(key, language).toLowerCase());
          }
        }
        if (const {'/menu', '/billing', '/tables'}.contains(route)) {
          index.add('tiffin');
          if (route == '/menu') {
            index.add(
              translatedLabel('trade_scanMenu', language).toLowerCase(),
            );
          }
        }
      }
    }
  }
  return labels;
}

/// Resolve the business profile before laying out the groups. A late
/// reordering could move a different action under the user's finger.
class ServicesPage extends StatefulWidget {
  const ServicesPage({super.key});
  @override
  State<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends State<ServicesPage> {
  late final _profile = BusinessProfileStore.load();
  @override
  Widget build(BuildContext context) => FutureBuilder<BusinessKind>(
    future: _profile,
    builder: (_, result) => result.connectionState != ConnectionState.done
        ? const Center(child: CircularProgressIndicator())
        : ServicesScreen(kind: result.data ?? BusinessKind.personal),
  );
}

/// The Services menu, grouped by purpose and limited to features available in this build.
class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key, this.kind = BusinessKind.personal});
  final BusinessKind kind;

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

/// Sections whose tiles start with a route in [prefixes] come first, in that order. The rest keep their order.
List<ServiceSection> prioritizeSections(
  List<ServiceSection> sections,
  List<String> prefixes,
) {
  final ordered = <ServiceSection>[];
  void addAll(Iterable<ServiceSection> more) {
    for (final s in more) {
      if (!ordered.contains(s)) ordered.add(s);
    }
  }

  for (final prefix in prefixes) {
    addAll(
      sections.where(
        (s) => s.items.any((i) => i.route?.startsWith(prefix) ?? false),
      ),
    );
  }
  addAll(sections.where((s) => s.items.any((i) => i.route == '/ledger')));
  addAll(sections.where((s) => s.items.any((i) => i.route == '/reminders')));
  addAll(sections);
  return ordered;
}

class _ServicesScreenState extends State<ServicesScreen> {
  String _query = '';
  final _search = TextEditingController();
  final _scroll = ScrollController();
  List<String> get _priorityPrefixes => [
    for (final m in visibleModulesFor(widget.kind))
      if (m.routePrefix != null) m.routePrefix!,
  ];

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _filter(String value) {
    if (_scroll.hasClients && _scroll.positions.length == 1) _scroll.jumpTo(0);
    setState(() => _query = value);
  }

  /// The sections with only the tiles whose names match the search.
  List<ServiceSection> get _matching {
    final q = _query.trim().toLowerCase();
    final sections = _sections;
    final ordered = prioritizeSections(sections, _priorityPrefixes);
    final words = q.split(RegExp(r'\s+'));
    final results = <ServiceSection>[];
    final shown = <String>{};
    for (final section in ordered) {
      final groupMatches =
          q.isEmpty ||
          "${section.title} ${section.subtitle ?? ''}".toLowerCase().contains(
            q,
          );
      final items = section.items.where((item) {
        if (!item.available(ApiConfig.offline) || !shown.add(item.route!)) {
          return false;
        }
        return groupMatches ||
            words.every(
              (word) =>
                  _serviceLabels[item.route]?.any(
                    (label) => label.contains(word),
                  ) ??
                  false,
            );
      }).toList();
      if (items.isNotEmpty) {
        results.add(
          ServiceSection(section.title, items, subtitle: section.subtitle),
        );
      }
    }
    return results;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final sections = _matching;
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(tr('ledger_svc_title')),
        // Search stays at the top of the screen, always visible while the list scrolls.
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(68),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => FocusScope.of(context).unfocus(),
              onChanged: _filter,
              decoration: InputDecoration(
                labelText: tr('ledger_svc_search'),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: tr('common_cancel'),
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          _filter('');
                        },
                      ),
                isDense: true,
              ),
            ),
          ),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final minColumn = MediaQuery.textScalerOf(context)
              .scale(340)
              .clamp(340, 540);
          final columns = constraints.maxWidth >= minColumn * 2 + 48 ? 2 : 1;
          if (columns == 1 && sections.isNotEmpty) {
            return ListView.builder(
              controller: _scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              itemCount: sections.length,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _ServiceSectionCard(section: sections[index]),
              ),
            );
          }
          return SingleChildScrollView(
            controller: _scroll,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: sections.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Text(
                          trf('ledger_svc_no_match', {'query': _query.trim()}),
                          style: TextStyle(color: c.muted),
                        ),
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var column = 0; column < columns; column++) ...[
                            if (column > 0) const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                children: [
                                  for (
                                    var i = column;
                                    i < sections.length;
                                    i += columns
                                  )
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 16,
                                      ),
                                      child: _ServiceSectionCard(
                                        section: sections[i],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Compact, always-visible groups keep every available feature discoverable.
class _ServiceSectionCard extends StatelessWidget {
  const _ServiceSectionCard({required this.section});
  final ServiceSection section;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return MonovaCard(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (section.items.length != 1 ||
              section.items.single.title != section.title)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      section.title,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    '${section.items.length}',
                    style: TextStyle(color: c.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          if (section.subtitle?.isNotEmpty == true)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                section.subtitle!,
                style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
              ),
            ),
          for (var i = 0; i < section.items.length; i++) ...[
            if (i > 0)
              Divider(height: 1, indent: 62, endIndent: 16, color: c.border),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              minVerticalPadding: 10,
              leading: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: c.accentStart.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  section.items[i].icon,
                  size: 20,
                  color: c.accentStart,
                ),
              ),
              title: Text(
                section.items[i].title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  height: 1.3,
                ),
              ),
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: c.muted,
                size: 20,
              ),
              onTap: () => context.push(section.items[i].route!),
            ),
          ],
        ],
      ),
    );
  }
}

/// The full list of sections, for Home's everything-in-one-place card.
List<ServiceSection> get allServiceSections => _sections;
