// Real biometrics on an emulator (or phone) with a PIN and an enrolled
// fingerprint. While it runs, touch the sensor from the host, e.g.:
//   while true; do adb -s emulator-5554 emu finger touch 1; sleep 1;
//     adb -s emulator-5554 emu finger remove 1; sleep 1; done
// Uses the real Keystore (flutter_secure_storage) and local_auth: nothing
// is faked except the vault directory.
import 'package:cofre/app/app.dart';
import 'package:cofre/core/crypto/kdf.dart';
import 'package:cofre/core/crypto/recovery_phrase.dart';
import 'package:cofre/core/platform/biometric_gate.dart';
import 'package:cofre/core/platform/key_vault.dart';
import 'package:cofre/features/ledger/data/seed.dart';
import 'package:cofre/features/vault/domain/vault_service.dart';
import 'package:cofre/features/vault/presentation/vault_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

Future<void> waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 90),
}) async {
  final end = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty && DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('real Keystore + fingerprint: create, lock, unlock', (
    tester,
  ) async {
    await initializeDateFormatting('es');
    final keys = SecureStorageKeyVault();
    final gate = LocalAuthBiometricGate();
    final caps = await gate.capabilities();
    expect(caps.deviceSecure, isTrue, reason: 'set a PIN first');
    expect(caps.biometricStrength, isNot(BiometricStrength.none));

    final base = await getApplicationSupportDirectory();
    final dir = await base.createTemp('it_bio');
    final container = ProviderContainer(
      overrides: [
        vaultServiceProvider.overrideWith(
          (ref) async => VaultService(
            directory: dir,
            keyVault: keys,
            gate: gate,
            kdf: KdfParams.standard,
          ),
        ),
        onVaultOpenedProvider.overrideWithValue((db, _) => seedDefaults(db)),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await keys.deleteKey();
      await dir.delete(recursive: true);
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CofreApp()),
    );
    await tester.pumpAndSettle();

    // Creating stores the key in the Keystore (may prompt for the finger).
    final creating = container
        .read(vaultControllerProvider.notifier)
        .create(RecoveryPhrase.generate());
    await waitFor(tester, find.text('Saldo del mes'));
    await creating;
    expect(find.text('Saldo del mes'), findsOneWidget);

    // Lock, then the unlock screen prompts; the host touches the sensor.
    final sw = Stopwatch()..start();
    await tester.tap(find.byTooltip('Bloquear'));
    await tester.pump();
    expect(find.text('Cofre está bloqueado'), findsOneWidget);
    await waitFor(tester, find.text('Saldo del mes'));
    expect(find.text('Saldo del mes'), findsOneWidget);
    // ignore: avoid_print
    print('biometric unlock round trip: ${sw.elapsedMilliseconds} ms');
  });
}
