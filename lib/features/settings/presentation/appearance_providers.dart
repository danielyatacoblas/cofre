import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/platform/haptics.dart';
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

/// "Vibración" in Ajustes. On by default.
class HapticsEnabledController extends Notifier<bool> {
  @override
  bool build() => ref.watch(initialPreferencesProvider).haptics;

  Future<void> set(bool enabled) async {
    if (enabled == state) return;
    state = enabled;
    final store = ref.read(preferencesStoreProvider);
    final current = await store.load();
    await store.save(current.copyWith(haptics: enabled));
  }
}

final hapticsEnabledProvider = NotifierProvider<HapticsEnabledController, bool>(
  HapticsEnabledController.new,
);

/// The device motor. Tests override it with a recording fake.
final deviceHapticsProvider = Provider<Haptics>((ref) => const SystemHaptics());

/// What screens call: the device motor, or silence when the user turned
/// vibration off.
final hapticsProvider = Provider<Haptics>(
  (ref) => ref.watch(hapticsEnabledProvider)
      ? ref.watch(deviceHapticsProvider)
      : const SilentHaptics(),
);
