import 'dart:math';

import 'package:cofre/core/crypto/recovery_phrase.dart';
import 'package:cofre/features/vault/presentation/onboarding_screen.dart';
import 'package:cofre/features/vault/presentation/recovery_screen.dart';
import 'package:cofre/features/vault/presentation/unlock_screen.dart';
import 'package:cofre/features/vault/presentation/vault_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Controller double: records calls and moves to scripted states.
class ScriptedVaultController extends VaultController {
  ScriptedVaultController(this.initial, {this.onUnlock, this.recoverOk = true});

  final VaultState initial;
  final VaultState Function()? onUnlock;
  final bool recoverOk;
  final created = <RecoveryPhrase>[];
  int unlockCalls = 0;
  final recovered = <String>[];

  @override
  VaultState build() => initial;

  @override
  Future<void> create(RecoveryPhrase phrase) async {
    created.add(phrase);
  }

  @override
  Future<void> unlock() async {
    unlockCalls++;
    if (onUnlock != null) state = onUnlock!();
  }

  @override
  Future<bool> recover(RecoveryPhrase phrase) async {
    recovered.add(phrase.canonical);
    return recoverOk;
  }
}

Widget wrap(Widget child, ScriptedVaultController ctrl) => ProviderScope(
  overrides: [vaultControllerProvider.overrideWith(() => ctrl)],
  child: MaterialApp(home: child),
);

void main() {
  final phrase = RecoveryPhrase.tryParse(
    RecoveryPhrase.wordlist.sublist(0, 16).join(' '),
  )!;

  group('Onboarding', () {
    testWidgets('requires writing down and confirming the phrase', (
      tester,
    ) async {
      final ctrl = ScriptedVaultController(
        const VaultState(VaultStatus.absent),
      );
      await tester.pumpWidget(
        wrap(
          OnboardingScreen(phraseFactory: () => phrase, random: Random(1)),
          ctrl,
        ),
      );

      await tester.tap(find.byKey(const Key('onboarding-start')));
      await tester.pumpAndSettle();
      expect(find.text('1. ${phrase.words[0]}'), findsOneWidget);

      // "Continue" is disabled until the checkbox is ticked.
      final next = find.byKey(const Key('phrase-next'));
      expect(tester.widget<FilledButton>(next).onPressed, isNull);
      await tester.tap(find.byKey(const Key('wrote-it-down')));
      await tester.pump();
      expect(tester.widget<FilledButton>(next).onPressed, isNotNull);
      await tester.tap(next);
      await tester.pumpAndSettle();

      // Wrong words are rejected and nothing is created.
      for (var i = 0; i < 3; i++) {
        await tester.enterText(find.byKey(Key('confirm-$i')), 'mal');
      }
      await tester.tap(find.byKey(const Key('create-vault')));
      await tester.pump();
      expect(find.textContaining('no coincide'), findsOneWidget);
      expect(ctrl.created, isEmpty);

      // Type the requested words (labels say which positions).
      for (var i = 0; i < 3; i++) {
        final field = tester.widget<TextField>(find.byKey(Key('confirm-$i')));
        final label = field.decoration!.labelText!;
        final pos = int.parse(label.split('#').last) - 1;
        await tester.enterText(
          find.byKey(Key('confirm-$i')),
          phrase.words[pos].toUpperCase(),
        );
      }
      await tester.tap(find.byKey(const Key('create-vault')));
      await tester.pumpAndSettle();
      expect(ctrl.created.single.canonical, phrase.canonical);
    });
  });

  group('Unlock', () {
    testWidgets('prompts on open and shows success', (tester) async {
      final ctrl = ScriptedVaultController(
        const VaultState(VaultStatus.locked),
        onUnlock: () => const VaultState(VaultStatus.unlocked),
      );
      await tester.pumpWidget(wrap(const UnlockScreen(), ctrl));
      await tester.pumpAndSettle();
      expect(ctrl.unlockCalls, 1);
    });

    testWidgets('shows the failure message and lets the user retry', (
      tester,
    ) async {
      final ctrl = ScriptedVaultController(
        const VaultState(VaultStatus.locked),
        onUnlock: () => const VaultState(
          VaultStatus.locked,
          message: 'No se pudo verificar tu identidad.',
        ),
      );
      await tester.pumpWidget(
        wrap(const UnlockScreen(autoPrompt: false), ctrl),
      );
      expect(ctrl.unlockCalls, 0);
      await tester.ensureVisible(find.byKey(const Key('unlock-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('unlock-button')));
      await tester.pumpAndSettle();
      expect(ctrl.unlockCalls, 1);
      expect(find.text('No se pudo verificar tu identidad.'), findsOneWidget);
    });

    testWidgets('invalidated key surfaces the recovery message', (
      tester,
    ) async {
      final ctrl = ScriptedVaultController(
        const VaultState(VaultStatus.locked),
        onUnlock: () => const VaultState(
          VaultStatus.needsRecovery,
          message: 'La llave del equipo ya no es válida',
        ),
      );
      await tester.pumpWidget(wrap(const UnlockScreen(), ctrl));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('unlock-message')), findsOneWidget);
    });
  });

  group('Recovery', () {
    testWidgets('validates the phrase format before trying', (tester) async {
      final ctrl = ScriptedVaultController(
        const VaultState(VaultStatus.needsRecovery),
      );
      await tester.pumpWidget(wrap(const RecoveryScreen(), ctrl));
      await tester.enterText(find.byKey(const Key('recovery-input')), 'hola');
      await tester.tap(find.byKey(const Key('recovery-submit')));
      await tester.pump();
      expect(find.byKey(const Key('recovery-error')), findsOneWidget);
      expect(ctrl.recovered, isEmpty);

      await tester.enterText(
        find.byKey(const Key('recovery-input')),
        phrase.canonical,
      );
      await tester.tap(find.byKey(const Key('recovery-submit')));
      await tester.pumpAndSettle();
      expect(ctrl.recovered.single, phrase.canonical);
    });

    testWidgets('wrong phrase shows an error', (tester) async {
      final ctrl = ScriptedVaultController(
        const VaultState(VaultStatus.needsRecovery),
        recoverOk: false,
      );
      await tester.pumpWidget(wrap(const RecoveryScreen(), ctrl));
      await tester.enterText(
        find.byKey(const Key('recovery-input')),
        phrase.canonical,
      );
      await tester.tap(find.byKey(const Key('recovery-submit')));
      await tester.pumpAndSettle();
      expect(find.text('La frase no abre esta bóveda.'), findsOneWidget);
    });
  });
}
