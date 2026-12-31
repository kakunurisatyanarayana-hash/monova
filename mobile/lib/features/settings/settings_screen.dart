import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/app_lock.dart';
import '../../core/automatic_backup.dart';
import '../../core/backup_schedule.dart';
import '../../core/cloud_sync.dart';
import '../../core/build_info.dart';
import '../../core/i18n.dart';
import '../../core/profile_store.dart';
import '../../core/social_links.dart';
import '../../core/ui/profile_avatar.dart';
import '../../core/sync/sync_config.dart';
import '../../core/theme_mode.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../state/providers.dart';
import '../lock/lock_screen.dart';
import 'assistant_model_card.dart';
import 'account_card.dart';
import 'business_type_row.dart';
import 'digest_card.dart';
import 'follow_rate_card.dart';

/// Settings in four short sections: your profile and appearance, security, your data, and the account (online build only).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(sessionProvider).isSignedIn;
    final pinOn = ref.watch(appLockProvider).status != LockStatus.disabled;
    final c = context.monova;
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('nav_settings'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const _ProfileCard(),
          const AccountCard(),
          const SizedBox(height: 22),
          SectionTitle(tr('set_appearance')),
          const SizedBox(height: 8),
          const _LanguageCard(),
          const SizedBox(height: 22),
          SectionTitle(tr('set_notif_section')),
          const SizedBox(height: 8),
          const DigestCard(),
          const SizedBox(height: 12),
          const FollowRateCard(),
          _SettingRow(
            icon: Icons.cake_outlined,
            title: tr('bd_title'),
            subtitle: tr('bd_sub'),
            onTap: () => context.push('/birthdays'),
          ),
          const SizedBox(height: 22),
          const BusinessTypeRow(),
          const SizedBox(height: 22),
          _SettingRow(
            icon: Icons.privacy_tip_outlined,
            title: tr('set_privacy_link'),
            subtitle: kPrivacyPolicyUrl,
            onTap: () => launchUrl(Uri.parse(kPrivacyPolicyUrl), mode: LaunchMode.externalApplication),
          ),
          const SizedBox(height: 22),
          SectionTitle(tr('set_security')),
          const SizedBox(height: 8),
          _SettingRow(
            icon: Icons.lock_outline_rounded,
            title: tr('set_app_pin'),
            subtitle: pinOn ? tr('set_pin_on') : tr('set_pin_off'),
            onTap: () => togglePinFromSettings(context, ref),
          ),
          const BiometricLockTile(),
          const SizedBox(height: 22),
          SectionTitle(tr('set_data_section')),
          const SizedBox(height: 8),
          FutureBuilder<BackupSchedule>(
            future: AutomaticBackup.load(),
            builder: (context, snapshot) {
              final s = snapshot.data;
              final times = [
                if (s?.localAt != null) s!.localAt!,
                if (s?.driveAt != null) s!.driveAt!,
              ]..sort();
              return _SettingRow(
                icon: Icons.backup_rounded,
                title: tr('nav_backup'),
                subtitle: s == null || !s.enabled
                    ? tr('set_backup_sub')
                    : s.localError.isNotEmpty || s.driveError.isNotEmpty
                    ? tr('auto_access_error')
                    : times.isEmpty
                    ? tr('auto_never')
                    : trf('auto_last', {
                        'date': times.first.toLocal().toString().substring(
                          0,
                          16,
                        ),
                      }),
                onTap: () => context.push('/backup'),
              );
            },
          ),
          _SettingRow(
            icon: Icons.grid_view_rounded,
            title: tr('nav_all_services'),
            subtitle: tr('set_services_sub'),
            onTap: () => context.push('/services'),
          ),
          if (syncEnabled) ...[
            const SizedBox(height: 22),
            SectionTitle(tr('set_sync_section')),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () async {
                final msg = await syncNow();
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(msg)));
                }
              },
              icon: const Icon(Icons.sync_rounded),
              label: Text(tr('set_sync_now')),
            ),
          ],
          if (!kIsWeb) ...[
            const SizedBox(height: 22),
            SectionTitle(tr('set_voice_section')),
            const SizedBox(height: 8),
            const AssistantModelCard(),
          ],
          // Works in every build: lock the app with its PIN, and sign out of the owner account when signed in.
          const SizedBox(height: 22),
          SectionTitle(tr('set_access_section')),
          const SizedBox(height: 8),
          if (ref.watch(appLockProvider).status == LockStatus.locked ||
              ref.watch(appLockProvider).status == LockStatus.unlocked)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => ref.read(appLockProvider.notifier).lockIfSet(),
              icon: const Icon(Icons.lock_outline_rounded),
              label: Text(tr('set_lock_now')),
            ),
          if (OwnerAccount.user != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: c.expense,
                side: BorderSide(color: c.expense),
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => OwnerAccount.signOut(),
              icon: const Icon(Icons.logout_rounded),
              label: Text(tr('set_signout_owner')),
            ),
          ],
          if (!ApiConfig.offline) ...[
            const SizedBox(height: 22),
            SectionTitle(tr('set_account_section')),
            const SizedBox(height: 8),
            if (signedIn)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.expense,
                  side: BorderSide(color: c.expense),
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: () async {
                  await ref.read(sessionProvider.notifier).logout();
                },
                icon: const Icon(Icons.logout_rounded),
                label: Text(tr('set_signout')),
              )
            else
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: () => context.push('/auth'),
                icon: const Icon(Icons.login_rounded),
                label: Text(tr('set_signin')),
              ),
          ],
          const SizedBox(height: 28),
          Center(
            child: Text(
              buildLabel,
              style: TextStyle(color: c.muted, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

/// One tappable row in Settings: icon, title, a short line of what it does, and a chevron.
class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MonovaCard(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: c.accentStart),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: c.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.muted),
          ],
        ),
      ),
    );
  }
}

/// Language and theme as chips: one tap each, no hidden menus.
class _LanguageCard extends ConsumerWidget {
  const _LanguageCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.monova;
    final lang = ref.watch(languageProvider);
    final mode = ref.watch(themeModeProvider);
    return MonovaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('settings_language'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final l in AppLang.values)
                ChoiceChip(
                  label: Text(l.label),
                  selected: l == lang,
                  onSelected: (_) => ref.read(languageProvider.notifier).set(l),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            tr('set_theme'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in AppThemeMode.values)
                ChoiceChip(
                  label: Text(themeLabel(m)),
                  selected: m == mode,
                  onSelected: (_) =>
                      ref.read(themeModeProvider.notifier).set(m),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            tr('settings_language_note'),
            style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }
}

/// The profile at the top of Settings. Tap to edit the name and contact details.
class _ProfileCard extends ConsumerWidget {
  const _ProfileCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.monova;
    final p = ref.watch(profileProvider).profile;
    final details = [
      if (p != null && p.phone.isNotEmpty) p.phone,
      if (p != null && p.email.isNotEmpty) p.email,
    ].join(' · ');
    return MonovaCard(
      padding: const EdgeInsets.all(14),
      onTap: () => context.push('/profile'),
      child: Row(
        children: [
          ProfileAvatar(name: p?.name ?? '', photo: p?.photo ?? '', radius: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p == null ? tr('set_add_name') : p.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  details.isEmpty ? tr('set_tap_edit') : details,
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: c.muted),
        ],
      ),
    );
  }
}
