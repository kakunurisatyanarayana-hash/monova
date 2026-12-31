import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../core/i18n.dart';

/// Everything kept private on this phone: passwords and notes, and saved cards. One place from Home.
class VaultHubScreen extends StatelessWidget {
  const VaultHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    Widget tile(IconData icon, String title, String subtitle, String route) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: MonovaCard(
            padding: const EdgeInsets.all(14),
            onTap: () => context.push(route),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: c.accentStart.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                  child: Icon(icon, color: c.accentStart),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: TextStyle(color: c.muted, fontSize: 12)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.muted),
              ],
            ),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('ledger_vault_hub_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Text(
              tr('ledger_vault_hub_note'),
              style: TextStyle(color: c.muted, height: 1.4),
            ),
          ),
          const SizedBox(height: 14),
          tile(Icons.key_rounded, tr('nav_vault'), tr('ledger_vault_hub_pw_sub'), '/vault'),
          tile(Icons.credit_card_rounded, tr('ledger_vault_hub_cards'), tr('ledger_vault_hub_cards_sub'), '/saved-cards'),
        ],
      ),
    );
  }
}
