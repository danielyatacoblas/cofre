import 'dart:io';
import 'dart:typed_data';

import 'package:cofre/core/crypto/kdf.dart';
import 'package:cofre/core/crypto/recovery_phrase.dart';
import 'package:cofre/core/platform/biometric_gate.dart';
import 'package:cofre/core/platform/haptics.dart';
import 'package:cofre/core/preferences/preferences_store.dart';
import 'package:cofre/features/ledger/presentation/tx_form_screen.dart';
import 'package:cofre/features/nfc/presentation/nfc_providers.dart';
import 'package:cofre/features/nfc/presentation/nfc_screen.dart';
import 'package:cofre/features/receipts/domain/receipt_service.dart';
import 'package:cofre/features/receipts/presentation/receipt_providers.dart';
import 'package:cofre/features/receipts/presentation/scan_screen.dart';
import 'package:cofre/features/settings/presentation/appearance_providers.dart';
import 'package:cofre/features/settings/presentation/settings_screen.dart';
import 'package:cofre/features/vault/domain/vault_service.dart';
import 'package:cofre/features/vault/presentation/recovery_screen.dart';
import 'package:cofre/features/vault/presentation/vault_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_nfc.dart';
import '../../support/fakes.dart';
import '../../support/harness.dart';
import '../nfc/nfc_screens_test.dart' show addTemplate;
import '../receipts/receipt_pipeline_test.dart' show FakeRecognizer;
import '../receipts/receipt_screens_test.dart' show FakeCapture;
import '../vault/vault_screens_test.dart' show ScriptedVaultController;

void main() {
  group('screens', () {
    Future<FakeHaptics> pumpForm(
      WidgetTester tester, {
      bool vibration = true,
    }) async {
      final haptics = FakeHaptics();
      final db = await openTestDb(tester, demo: false);
      await pumpScreen(
        tester,
        db,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => context.push('/tx/new'),
            child: const Text('open'),
          ),
        ),
        extraRoutes: [
          GoRoute(path: '/tx/new', builder: (_, _) => const TxFormScreen()),
        ],
        size: const Size(430, 932),
        overrides: [
          deviceHapticsProvider.overrideWithValue(haptics),
          initialPreferencesProvider.overrideWithValue(
            Preferences(haptics: vibration),
          ),
        ],
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return haptics;
    }

    Future<void> fillAndSave(WidgetTester tester) async {
      await tester.enterText(find.byKey(const Key('tx-amount')), '9.90');
      await tester.tap(find.byKey(const Key('tx-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Comida').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('tx-save')));
      await tester.tap(find.byKey(const Key('tx-save')));
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
    }

    testWidgets('category pick clicks, saving an expense taps lightly', (
      tester,
    ) async {
      final haptics = await pumpForm(tester);
      await fillAndSave(tester);
      expect(haptics.events, [HapticEvent.selection, HapticEvent.light]);
    });

    testWidgets('segmented control gives a selection click', (tester) async {
      final haptics = await pumpForm(tester);
      await tester.tap(find.text('Ingreso'));
      await tester.pumpAndSettle();
      expect(haptics.events, [HapticEvent.selection]);
    });

    testWidgets('with vibration off nothing is felt', (tester) async {
      final haptics = await pumpForm(tester, vibration: false);
      await fillAndSave(tester);
      expect(haptics.events, isEmpty);
    });

    testWidgets('logging an NFC tap taps lightly', (tester) async {
      final haptics = FakeHaptics();
      final db = await openTestDb(tester, demo: false);
      final t = await addTemplate(tester, db);
      await pumpScreen(
        tester,
        db,
        const NfcScreen(),
        overrides: [
          deviceHapticsProvider.overrideWithValue(haptics),
          nfcTagServiceProvider.overrideWithValue(FakeNfcService()),
        ],
      );
      await tester.tap(find.byKey(Key('nfc-quick-${t.id}')));
      await tester.pumpAndSettle();
      expect(haptics.events, [HapticEvent.light]);
    });

    testWidgets('OCR failure vibrates as an error', (tester) async {
      final haptics = FakeHaptics();
      final db = await openTestDb(tester, demo: false);
      await pumpScreen(
        tester,
        db,
        const ScanScreen(),
        overrides: [
          deviceHapticsProvider.overrideWithValue(haptics),
          receiptCaptureProvider.overrideWithValue(
            FakeCapture(Uint8List.fromList([1, 2])),
          ),
          receiptServiceProvider.overrideWithValue(
            ReceiptService(
              recognizer: FakeRecognizer(''),
              sanitize: (b) async => null,
            ),
          ),
        ],
      );
      await tester.tap(find.byKey(const Key('scan-camera')));
      await tester.pumpAndSettle();
      expect(haptics.events, [HapticEvent.error]);
    });

    testWidgets('malformed recovery phrase vibrates as an error', (
      tester,
    ) async {
      final haptics = FakeHaptics();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            deviceHapticsProvider.overrideWithValue(haptics),
            vaultControllerProvider.overrideWith(
              () => ScriptedVaultController(
                const VaultState(VaultStatus.needsRecovery),
              ),
            ),
          ],
          child: const MaterialApp(home: RecoveryScreen()),
        ),
      );
      await tester.enterText(find.byKey(const Key('recovery-input')), 'hola');
      await tester.tap(find.byKey(const Key('recovery-submit')));
      await tester.pump();
      expect(haptics.events, [HapticEvent.error]);
    });

    testWidgets('"Vibración" switch turns haptics off and is saved', (
      tester,
    ) async {
      final store = MemoryPreferencesStore();
      final db = await openTestDb(tester, demo: false);
      await pumpScreen(
        tester,
        db,
        const SettingsScreen(),
        overrides: [preferencesStoreProvider.overrideWithValue(store)],
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(container.read(hapticsProvider), isA<SystemHaptics>());

      final toggle = find.byKey(const Key('settings-haptics'));
      await tester.scrollUntilVisible(toggle, 100);
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      expect(container.read(hapticsProvider), isA<SilentHaptics>());
      expect(store.saved.haptics, isFalse);
    });
  });

  group('vault controller', () {
    late Directory dir;
    late FakeKeyVault keys;
    late FakeBiometricGate gate;
    late FakeHaptics haptics;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('cofre_haptics_test');
      keys = FakeKeyVault(authOnRead: false);
      gate = FakeBiometricGate();
      haptics = FakeHaptics();
    });

    tearDown(() => dir.delete(recursive: true));

    Future<(ProviderContainer, RecoveryPhrase)> lockedVault() async {
      final c = ProviderContainer(
        overrides: [
          deviceHapticsProvider.overrideWithValue(haptics),
          vaultServiceProvider.overrideWith(
            (ref) async => VaultService(
              directory: dir,
              keyVault: keys,
              gate: gate,
              kdf: KdfParams.testing,
            ),
          ),
        ],
      );
      addTearDown(() async {
        await c.read(vaultControllerProvider.notifier).lock();
        c.dispose();
      });
      while (c.read(vaultControllerProvider).status == VaultStatus.loading) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      final phrase = RecoveryPhrase.generate();
      final ctrl = c.read(vaultControllerProvider.notifier);
      await ctrl.create(phrase);
      await ctrl.lock();
      haptics.events.clear();
      return (c, phrase);
    }

    test('unlocking taps lightly', () async {
      final (c, _) = await lockedVault();
      await c.read(vaultControllerProvider.notifier).unlock();
      expect(c.read(vaultControllerProvider).isOpen, isTrue);
      expect(haptics.events, [HapticEvent.light]);
    });

    test('failed unlock vibrates as an error, cancel stays quiet', () async {
      final (c, _) = await lockedVault();
      final ctrl = c.read(vaultControllerProvider.notifier);
      gate.result = AuthResult.failed;
      await ctrl.unlock();
      expect(haptics.events, [HapticEvent.error]);

      gate.result = AuthResult.cancelled;
      await ctrl.unlock();
      expect(haptics.events, [HapticEvent.error]);
    });

    test('wrong recovery phrase vibrates, the right one taps', () async {
      final (c, phrase) = await lockedVault();
      final ctrl = c.read(vaultControllerProvider.notifier);
      expect(await ctrl.recover(RecoveryPhrase.generate()), isFalse);
      expect(haptics.events, [HapticEvent.error]);
      expect(await ctrl.recover(phrase), isTrue);
      expect(haptics.events, [HapticEvent.error, HapticEvent.light]);
    });
  });
}
