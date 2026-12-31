import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'i18n.dart';
import 'local_store.dart';

const themeKey = 'monova.theme';

enum AppThemeMode {
  system,
  light,
  dark,
  grey;

  ThemeMode get materialMode => switch (this) {
    AppThemeMode.system => ThemeMode.system,
    AppThemeMode.dark => ThemeMode.dark,
    AppThemeMode.light || AppThemeMode.grey => ThemeMode.light,
  };
}

class ThemeController extends Notifier<AppThemeMode> {
  @override
  AppThemeMode build() {
    _load();
    return AppThemeMode.system;
  }

  Future<void> _load() async {
    final store = await LocalStore.open();
    final raw = store.readList(themeKey);
    final name = raw.isEmpty ? null : '${raw.first['mode']}';
    if (!ref.mounted || _changed) return;
    state = switch (name) {
      'grey' => AppThemeMode.grey,
      'light' => AppThemeMode.light,
      'dark' => AppThemeMode.dark,
      _ => AppThemeMode.system,
    };
  }

  bool _changed = false;

  Future<void> set(AppThemeMode mode) async {
    _changed = true;
    if (mode == state) return;
    state = mode;
    final store = await LocalStore.open();
    await store.writeList(themeKey, [
      {'mode': mode.name},
    ], notify: false);
  }
}

final themeModeProvider = NotifierProvider<ThemeController, AppThemeMode>(
  ThemeController.new,
);

/// Short label for each theme choice, shown in menus.
String themeLabel(AppThemeMode mode) => switch (mode) {
  AppThemeMode.grey => tr('theme_grey'),
  AppThemeMode.light => tr('theme_light'),
  AppThemeMode.dark => tr('theme_dark'),
  AppThemeMode.system => tr('theme_system'),
};
