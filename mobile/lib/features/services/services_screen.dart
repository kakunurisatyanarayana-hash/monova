import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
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
List<ServiceSection> get _sections => [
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
        title: tr('ledger_svc_calc_panchang'),
        icon: Icons.calendar_month_rounded,
        route: '/tools/calendar',
      ),
      ServiceItem(
        title: tr('ledger_svc_calc_clocks'),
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
  ServiceSection(
    tr('ledger_svc_credit_sec'),
    subtitle: tr('ledger_svc_credit_sub'),
    [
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
        title: tr('ledger_svc_loans'),
        icon: Icons.directions_car_rounded,
        route: '/loans',
      ),
      ServiceItem(
        title: tr('nav_credit_cards'),
        icon: Icons.credit_card_rounded,
        route: '/cards',
      ),
    ],
  ),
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

/// The Services menu, grouped by what each service is for. Features that need an account are marked in the offline build.
class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  String _query = '';

  /// The sections with only the tiles whose names match the search.
  List<ServiceSection> get _matching {
    final q = _query.trim().toLowerCase();
    return [
      for (final section in _sections)
        if (section.items.any(
          (i) =>
              i.available(ApiConfig.offline) &&
              (q.isEmpty ||
                  '${i.title} ${section.title} ${section.subtitle ?? ''}'
                      .toLowerCase()
                      .contains(q)),
        ))
          ServiceSection(section.title, [
            for (final item in section.items)
              if (item.available(ApiConfig.offline) &&
                  (q.isEmpty ||
                      '${item.title} ${section.title} ${section.subtitle ?? ''}'
                          .toLowerCase()
                          .contains(q)))
                item,
          ], subtitle: section.subtitle),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final offline = ApiConfig.offline;
    final sections = _matching;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('ledger_svc_title')),
        // Search stays at the top of the screen, always visible while the list scrolls.
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(68),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                labelText: tr('ledger_svc_search'),
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
              ),
            ),
          ),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              if (_query.trim().isEmpty) ...[
                SectionTitle(tr('safe_start')),
                const SizedBox(height: 8),
                for (final item in [
                  (
                    title: tr('ux_people'),
                    subtitle: tr('ledger_svc_credit_sub'),
                    icon: Icons.people_outline,
                    route: '/ledger',
                  ),
                  (
                    title: tr('ledger_svc_income_spend'),
                    subtitle: tr('home_each_day'),
                    icon: Icons.swap_vert_rounded,
                    route: '/entries',
                  ),
                  (
                    title: tr('ledger_svc_groups'),
                    subtitle: tr('ledger_svc_split_sub'),
                    icon: Icons.groups_rounded,
                    route: '/groups',
                  ),
                  (
                    title: tr('nav_backup'),
                    subtitle: tr('auto_title'),
                    icon: Icons.backup_rounded,
                    route: '/backup',
                  ),
                ])
                  ListTile(
                    leading: Icon(item.icon),
                    title: Text(item.title),
                    subtitle: Text(
                      item.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(item.route),
                  ),
                const SizedBox(height: 16),
              ],
              Text(
                offline
                    ? tr('ledger_svc_offline_note')
                    : tr('ledger_svc_online_note'),
                style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
              ),
              if (sections.isEmpty) ...[
                const SizedBox(height: 40),
                Center(
                  child: Text(
                    trf('ledger_svc_no_match', {'query': _query.trim()}),
                    style: TextStyle(color: c.muted),
                  ),
                ),
              ],
              for (final section in sections)
                ExpansionTile(
                  key: ValueKey('${section.title}-${_query.trim().isNotEmpty}'),
                  initiallyExpanded: _query.trim().isNotEmpty,
                  title: Text(section.title),
                  subtitle: section.subtitle == null
                      ? null
                      : Text(
                          section.subtitle!,
                          style: TextStyle(color: c.muted, fontSize: 12),
                        ),
                  children: [
                    _TileGrid(
                      children: [
                        for (final item in section.items)
                          _ServiceTile(item: item, offline: offline),
                      ],
                    ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Every tile is the same size and sits on the same column grid in every section. The number of columns
/// follows the screen width, so a section with one tile still lines up with the rest, and nothing is stretched.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.children});

  final List<Widget> children;

  // Every tile has exactly this size, so none is stretched or squeezed by the screen width.
  static const _tileWidth = 180.0;
  static const _tileHeight = 128.0;
  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) {
    return EqualTileGrid(
      minTileWidth: _tileWidth,
      tileHeight: _tileHeight,
      gap: _gap,
      children: children,
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.item, required this.offline});

  final ServiceItem item;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final available = item.available(offline);
    final needsOnline = item.route != null && !available;
    final badge = available
        ? null
        : (needsOnline
              ? tr('ledger_svc_badge_online')
              : tr('ledger_svc_badge_soon'));
    return Tooltip(
      message: item.title,
      child: MonovaCard(
        padding: const EdgeInsets.all(12),
        onTap: () {
          if (available) {
            context.push(item.route!);
          } else {
            FormSheet.show<void>(
              context,
              title: item.title,
              child: Text(
                needsOnline
                    ? tr('ledger_svc_needs_account')
                    : (item.note ?? tr('ledger_svc_planned')),
                style: const TextStyle(height: 1.45),
              ),
            );
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: available ? c.accentStart : c.border,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    item.icon,
                    size: 20,
                    color: available ? c.onAccent : c.muted,
                  ),
                ),
                const Spacer(),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: c.warning.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      badge,
                      style: TextStyle(
                        color: c.warning,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const Spacer(),
            // The full name is shown, wrapping onto a second line if needed, so no label is cut off.
            Text(
              item.title,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                height: 1.25,
                color: available ? c.ink : c.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The full list of sections, for Home's everything-in-one-place card.
List<ServiceSection> get allServiceSections => _sections;
