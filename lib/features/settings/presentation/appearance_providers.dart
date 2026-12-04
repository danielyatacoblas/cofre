import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/preferences/preferences_store.dart';

/// Overridden in `main` with the file store.
final preferencesStoreProvider = Provider<PreferencesStore>(
  (ref) => MemoryPreferencesStore(),
);

/// Preferences read before `runApp`, so the first frame already has the
/// chosen theme.
final initialPreferencesProvider = Provider<Preferences>(
  (ref) => const Preferences(),
);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(initialPreferencesProvider).themeMode;

  Future<void> set(ThemeMode mode) async {
    if (mode == state) return;
    state = mode;
    final store = ref.read(preferencesStoreProvider);
    final current = await store.load();
    await store.save(current.copyWith(themeMode: mode));
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);
