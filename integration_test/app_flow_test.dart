// Runs on a physical Android phone:
//   flutter test integration_test
// Uses the real encrypted database on the device and fake biometrics, so it
// can run unattended. Real biometric prompts are covered by the manual
// checklist in PROGRESO.md ("Verificar en equipo real").
import 'dart:convert';
import 'dart:io';

import 'package:cofre/app/app.dart';
import 'package:cofre/core/crypto/secure_random.dart';
import 'package:cofre/core/db/database.dart';
import 'package:cofre/core/crypto/kdf.dart';
import 'package:cofre/core/crypto/recovery_phrase.dart';
import 'package:cofre/features/ledger/data/seed.dart';
import 'package:cofre/features/vault/domain/vault_service.dart';
import 'package:cofre/features/vault/presentation/vault_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as s3;

import '../test/support/fakes.dart';

/// Pumps until [finder] matches: real Argon2id and file I/O take seconds in
/// a debug build, longer than pumpAndSettle waits.
Future<void> waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 60),
}) async {
  final end = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty && DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<(ProviderContainer, FakeKeyVault)> boot(WidgetTester tester) async {
    await initializeDateFormatting('es');
    final base = await getApplicationSupportDirectory();
    final dir = await base.createTemp('it_vault');
    final keys = FakeKeyVault();
    final container = ProviderContainer(
      overrides: [
        vaultServiceProvider.overrideWith(
          (ref) async => VaultService(
            directory: dir,
            keyVault: keys,
            gate: FakeBiometricGate(),
            kdf: KdfParams.standard,
          ),
        ),
        onVaultOpenedProvider.overrideWithValue((db, _) => seedDefaults(db)),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CofreApp()),
    );
    await tester.pumpAndSettle();
    return (container, keys);
  }

  testWidgets('SQLite3MultipleCiphers on the device: file unreadable', (
    tester,
  ) async {
    final dir = await Directory.systemTemp.createTemp('it_db');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/vault.db');
    final key = randomBytes(32);
    final db = AppDatabase.openEncrypted(file, key);
    await db
        .into(db.accounts)
        .insert(
          AccountsCompanion.insert(
            name: 'Billetera secreta',
            kind: AccountKind.cash,
            currency: 'PEN',
          ),
        );
    final cipher = await db.customSelect('PRAGMA cipher;').getSingle();
    await db.close();

    final bytes = await file.readAsBytes();
    expect(
      ascii.decode(bytes.sublist(0, 15), allowInvalid: true),
      isNot('SQLite format 3'),
    );
    expect(latin1.decode(bytes).contains('Billetera secreta'), isFalse);
    final plain = s3.sqlite3.open(file.path);
    expect(() => plain.select('SELECT * FROM accounts'), throwsA(anything));
    plain.close();
    final again = AppDatabase.openEncrypted(file, key);
    expect(
      (await again.select(again.accounts).get()).single.name,
      'Billetera secreta',
    );
    await again.close();
    // ignore: avoid_print
    print('device cipher: ${cipher.data.values.first}');
  });

  testWidgets('add an expense through the UI', (tester) async {
    final (container, _) = await boot(tester);
    await container
        .read(vaultControllerProvider.notifier)
        .create(RecoveryPhrase.generate());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('home-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('tx-amount')), '18,50');
    await tester.tap(find.byKey(const Key('tx-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comida').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('tx-merchant')),
      'Pollería Don Ernesto',
    );
    await tester.ensureVisible(find.byKey(const Key('tx-save')));
    await tester.tap(find.byKey(const Key('tx-save')));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    await tester.tap(find.text('Movimientos'));
    await tester.pumpAndSettle();
    expect(find.text('Pollería Don Ernesto'), findsOneWidget);
    expect(find.text('-S/ 18.50'), findsOneWidget);
  });

  testWidgets('create vault → lock → unlock → recover after invalidation', (
    tester,
  ) async {
    await initializeDateFormatting('es');
    final base = await getApplicationSupportDirectory();
    final dir = await base.createTemp('it_vault');
    final keys = FakeKeyVault();
    final gate = FakeBiometricGate();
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
      await dir.delete(recursive: true);
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CofreApp()),
    );
    await tester.pumpAndSettle();
    final ctrl = container.read(vaultControllerProvider.notifier);

    final phrase = RecoveryPhrase.generate();
    await ctrl.create(phrase);
    await tester.pumpAndSettle();
    expect(find.text('Saldo del mes'), findsOneWidget);

    // Lock from the home screen: the unlock screen shows and, as on a real
    // phone, prompts right away; the (fake) biometric check succeeds.
    await tester.tap(find.byTooltip('Bloquear'));
    await tester.pump();
    expect(find.text('Cofre está bloqueado'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Saldo del mes'), findsOneWidget);
    expect(container.read(vaultControllerProvider).isOpen, isTrue);

    // A new fingerprint invalidates the Keystore key: next unlock needs
    // the recovery phrase.
    keys.invalidate();
    await tester.tap(find.byTooltip('Bloquear'));
    await waitFor(tester, find.text('Recuperar bóveda'));
    expect(find.text('Recuperar bóveda'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('recovery-input')),
      phrase.canonical,
    );
    await tester.tap(find.byKey(const Key('recovery-submit')));
    await waitFor(tester, find.text('Saldo del mes'));
    expect(find.text('Saldo del mes'), findsOneWidget);
    expect(keys.stored, isNotNull);
  });
}
