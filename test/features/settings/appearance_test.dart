import 'package:cofre/app/theme.dart';
import 'package:cofre/core/design/tokens.dart';
import 'package:cofre/core/preferences/preferences_store.dart';
import 'package:cofre/features/settings/presentation/appearance_providers.dart';
import 'package:cofre/features/settings/presentation/settings_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<MemoryPreferencesStore> pump(
    WidgetTester tester, {
    ThemeMode initial = ThemeMode.system,
  }) async {
    tester.view.physicalSize = const Size(360, 690) * 3;
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final store = MemoryPreferencesStore(Preferences(themeMode: initial));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesStoreProvider.overrideWithValue(store),
          initialPreferencesProvider.overrideWithValue(store.saved),
        ],
        child: Consumer(
          builder: (_, ref, _) => MaterialApp(
            theme: buildTheme(Brightness.light),
            darkTheme: buildTheme(Brightness.dark),
            themeMode: ref.watch(themeModeProvider),
            themeAnimationDuration: CofreMotion.medium,
            home: const SettingsScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('settings-theme')));
    await tester.pumpAndSettle();
    return store;
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(SettingsScreen)));

  Brightness brightness(WidgetTester tester) =>
      Theme.of(tester.element(find.text('Ajustes'))).brightness;

  testWidgets('shows the three options and the saved one', (tester) async {
    await pump(tester, initial: ThemeMode.dark);
    expect(find.text('Apariencia'), findsOneWidget);
    for (final key in ['theme-system', 'theme-light', 'theme-dark']) {
      expect(find.byKey(Key(key)), findsOneWidget);
    }
    final button = tester.widget<SegmentedButton<ThemeMode>>(
      find.byKey(const Key('settings-theme')),
    );
    expect(button.selected, {ThemeMode.dark});
    expect(brightness(tester), Brightness.dark);
  });

  testWidgets('changing the option updates provider, store and theme', (
    tester,
  ) async {
    final store = await pump(tester);
    expect(brightness(tester), Brightness.light); // follows the platform

    await tester.tap(find.byKey(const Key('theme-dark')));
    await tester.pumpAndSettle();
    expect(container(tester).read(themeModeProvider), ThemeMode.dark);
    expect(store.saved.themeMode, ThemeMode.dark);
    expect(brightness(tester), Brightness.dark);
    expect(
      Theme.of(tester.element(find.text('Ajustes')))
          .extension<CofrePalette>()
          ?.background,
      CofrePalette.dark.background,
    );

    await tester.tap(find.byKey(const Key('theme-light')));
    await tester.pumpAndSettle();
    expect(container(tester).read(themeModeProvider), ThemeMode.light);
    expect(store.saved.themeMode, ThemeMode.light);
    expect(brightness(tester), Brightness.light);

    await tester.tap(find.byKey(const Key('theme-system')));
    await tester.pumpAndSettle();
    expect(store.saved.themeMode, ThemeMode.system);
    expect(store.saves, 3);
  });

  testWidgets('re-selecting the current option does not save', (tester) async {
    final store = await pump(tester, initial: ThemeMode.light);
    await tester.tap(find.byKey(const Key('theme-light')));
    await tester.pumpAndSettle();
    expect(store.saves, 0);
  });

  testWidgets('theme change animates through the palette', (tester) async {
    await pump(tester, initial: ThemeMode.light);
    await tester.tap(find.byKey(const Key('theme-dark')));
    await tester.pump();
    await tester.pump(CofreMotion.medium ~/ 2);
    final mid = Theme.of(tester.element(find.text('Ajustes')))
        .extension<CofrePalette>()!
        .background;
    expect(mid, isNot(CofrePalette.light.background));
    expect(mid, isNot(CofrePalette.dark.background));
    await tester.pumpAndSettle();
  });
}
