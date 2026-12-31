import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/theme_mode.dart';

/// Language picker for the top bar and Settings. Shows the current language code and a check on the chosen one.
class LanguageMenuButton extends ConsumerWidget {
  const LanguageMenuButton({super.key, this.compact = false});

  /// Icon only, for the phone top bar.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(languageProvider);
    // A sheet, not a popup menu: a popup on a phone showed only a few languages before it needed scrolling.
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: () => showLanguageSheet(context),
      child: Tooltip(
        message: tr('settings_language'),
        child: _PillButton(icon: Icons.translate_rounded, label: lang.label, compact: compact),
      ),
    );
  }
}

/// English names shown under each language's own name in the picker.
const _languageEnglishNames = {
  AppLang.en: 'English', AppLang.hi: 'Hindi', AppLang.te: 'Telugu', AppLang.bn: 'Bengali', AppLang.mr: 'Marathi',
  AppLang.ta: 'Tamil', AppLang.kn: 'Kannada', AppLang.ml: 'Malayalam', AppLang.gu: 'Gujarati', AppLang.pa: 'Punjabi',
  AppLang.or: 'Odia', AppLang.ur: 'Urdu', AppLang.as: 'Assamese',
};

/// Every language the app can show, in one scrollable list. Picking one changes the whole app at once.
Future<void> showLanguageSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final current = ref.watch(languageProvider);
        final c = ctx.monova;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.75),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Text(tr('settings_language'), style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 16)),
              ),
              for (final l in AppLang.values)
                ListTile(
                  title: Text(l.label, style: TextStyle(fontWeight: l == current ? FontWeight.w800 : FontWeight.w500)),
                  subtitle: Text(_languageEnglishNames[l] ?? l.code),
                  trailing: l == current ? Icon(Icons.check_rounded, color: c.accentStart) : null,
                  onTap: () {
                    ref.read(languageProvider.notifier).set(l);
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        );
      },
    ),
  );
}

/// Theme picker shared by both headers.
class ThemeMenuButton extends ConsumerWidget {
  const ThemeMenuButton({super.key, this.compact = false});

  /// Icon only, for the phone top bar.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.monova;
    final mode = ref.watch(themeModeProvider);
    final icon = switch (mode) {
      AppThemeMode.grey => Icons.contrast_rounded,
      AppThemeMode.light => Icons.light_mode_rounded,
      AppThemeMode.dark => Icons.dark_mode_rounded,
      AppThemeMode.system => Icons.brightness_auto_rounded,
    };
    return PopupMenuButton<AppThemeMode>(
      tooltip: tr('home_theme'),
      onSelected: (m) => ref.read(themeModeProvider.notifier).set(m),
      itemBuilder: (_) => [
        for (final m in AppThemeMode.values)
          PopupMenuItem<AppThemeMode>(
            value: m,
            child: Row(
              children: [
                SizedBox(width: 22, child: m == mode ? Icon(Icons.check_rounded, size: 18, color: c.accentStart) : null),
                Flexible(child: Text(themeLabel(m))),
              ],
            ),
          ),
      ],
      child: _PillButton(icon: icon, label: themeLabel(mode), compact: compact),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({required this.icon, required this.label, this.compact = false});

  final IconData icon;
  final String label;

  /// Icon only, for the crowded phone top bar. The full label stays in the tooltip.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final decoration = BoxDecoration(
      color: c.raised.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: c.border),
    );
    if (compact) {
      return Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: decoration,
        child: Icon(icon, size: 18, color: c.accentStart),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: decoration,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: c.accentStart),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: c.ink, fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(width: 2),
          Icon(Icons.expand_more_rounded, size: 16, color: c.muted),
        ],
      ),
    );
  }
}
