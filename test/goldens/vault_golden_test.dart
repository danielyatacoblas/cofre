@Tags(['golden'])
library;

import 'package:cofre/app/theme.dart';
import 'package:cofre/features/vault/presentation/onboarding_screen.dart';
import 'package:cofre/features/vault/presentation/unlock_screen.dart';
import 'package:cofre/features/vault/presentation/vault_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/vault/vault_screens_test.dart' show ScriptedVaultController;
import 'ledger_golden_test.dart' show sizes;

void main() {
  final screens = <String, Widget Function()>{
    'unlock': () => const UnlockScreen(autoPrompt: false),
    'onboarding': () => const OnboardingScreen(),
  };
  for (final screen in screens.entries) {
    for (final size in sizes.entries) {
      for (final brightness in Brightness.values) {
        final name = '${screen.key}_${size.key}_${brightness.name}';
        testWidgets('golden $name', (tester) async {
          tester.view.physicalSize = size.value * 3;
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                vaultControllerProvider.overrideWith(
                  () => ScriptedVaultController(
                    const VaultState(VaultStatus.locked),
                  ),
                ),
              ],
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: buildTheme(brightness),
                home: screen.value(),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('files/$name.png'),
          );
        });
      }
    }
  }
}
