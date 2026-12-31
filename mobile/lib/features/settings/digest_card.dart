import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n.dart';
import '../../core/local_store.dart';
import '../../core/morning_digest.dart';
import '../../core/notify.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Turns the morning digest on or off. Turning it on asks for notification permission first.
/// Turning it off removes the digests that were already scheduled.
class DigestCard extends StatefulWidget {
  const DigestCard({super.key});

  @override
  State<DigestCard> createState() => _DigestCardState();
}

class _DigestCardState extends State<DigestCard> {
  bool _morning = true;
  bool _evening = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = await LocalStore.open();
    if (!mounted) return;
    setState(() {
      _morning = store.readFlag(digestFlagKey) ?? true;
      _evening = store.readFlag(eveningFlagKey) ?? true;
    });
  }

  /// Saves one switch and refreshes the alerts. Turning anything on asks for notification permission first.
  Future<void> _set({
    required String flag,
    required bool value,
    required void Function(bool) apply,
  }) async {
    setState(() => apply(value));
    final store = await LocalStore.open();
    await store.writeFlag(flag, value);
    if (value && reminderAlertsSupported) {
      await requestReminderAlertPermission();
    }
    await refreshMorningDigest();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    if (!reminderAlertsSupported) {
      return MonovaCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('ux_auto_help')),
            const SizedBox(height: 8),
            Text(tr('rem_web_note'), style: TextStyle(color: c.muted)),
            TextButton.icon(
              onPressed: () => context.push('/reminders'),
              icon: const Icon(Icons.notifications_active_outlined),
              label: Text(tr('reminders_title')),
            ),
          ],
        ),
      );
    }
    return MonovaCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(tr('ux_auto_help')),
          ),
          SwitchListTile(
            value: _morning,
            onChanged: (v) =>
                _set(flag: digestFlagKey, value: v, apply: (x) => _morning = x),
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            title: Text(
              tr('dg_setting_title'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              tr('dg_setting_sub'),
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
          ),
          SwitchListTile(
            value: _evening,
            onChanged: (v) => _set(
              flag: eveningFlagKey,
              value: v,
              apply: (x) => _evening = x,
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            title: Text(
              tr('dg_log_setting_title'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              tr('dg_log_setting_sub'),
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
