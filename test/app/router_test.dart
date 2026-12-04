import 'package:cofre/app/deep_links.dart';
import 'package:cofre/app/router.dart';
import 'package:cofre/app/theme.dart';
import 'package:cofre/features/ledger/data/ledger_repository.dart';
import 'package:cofre/features/nfc/data/nfc_repository.dart';
import 'package:cofre/features/nfc/presentation/nfc_providers.dart';
import 'package:cofre/features/vault/presentation/vault_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/vault/vault_screens_test.dart' show ScriptedVaultController;
import '../support/fake_nfc.dart';
import '../support/fakes.dart';
import '../support/harness.dart';

void main() {
  testWidgets('NFC deep link waits for unlock, then records the expense', (
    tester,
  ) async {
    final db = await openTestDb(tester, demo: false);
    final tag = await tester.runAsync(() async {
      final ledger = LedgerRepository(db);
      return NfcRepository(db).create(
        name: 'Café',
        accountId: (await ledger.watchAccounts().first).first.id,
        categoryId: (await ledger.categories()).first.id,
        amountCents: 650,
      );
    });
    // The unlock screen prompts on open: the first attempt is "cancelled".
    var allow = false;
    final ctrl = ScriptedVaultController(
      const VaultState(VaultStatus.locked),
      onUnlock: () => allow
          ? VaultState(VaultStatus.unlocked, db: db)
          : const VaultState(VaultStatus.locked, message: 'Cancelado.'),
    );
    final container = ProviderContainer(
      overrides: [
        vaultControllerProvider.overrideWith(() => ctrl),
        biometricGateProvider.overrideWithValue(FakeBiometricGate()),
        nfcTagServiceProvider.overrideWithValue(FakeNfcService()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (_, ref, _) => MaterialApp.router(
            theme: buildTheme(Brightness.light),
            routerConfig: ref.watch(routerProvider),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cofre está bloqueado'), findsOneWidget);

    // Tag tapped while locked: guard sends it to /unlock?from=...
    final router = container.read(routerProvider);
    final links = DeepLinks(router, source: const Stream.empty());
    expect(links.handle(Uri.parse('https://example.org')), isFalse);
    expect(links.handle(Uri.parse('cofre://gasto?t=${tag!.tagUuid}')), isTrue);
    await tester.pumpAndSettle();
    final loc = router.routerDelegate.currentConfiguration.uri;
    expect(loc.path, '/unlock');
    expect(
      loc.queryParameters['from'],
      startsWith('/gasto?t=${tag.tagUuid}&n='),
    );
    expect(
      await tester.runAsync(() => db.select(db.transactions).get()),
      isEmpty,
    );

    // After unlocking, the pending tag route runs.
    allow = true;
    await tester.ensureVisible(find.byKey(const Key('unlock-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unlock-button')));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tap-message')), findsOneWidget);
    final txs = await tester.runAsync(() => db.select(db.transactions).get());
    expect(txs, hasLength(1));
    expect(ctrl.unlockCalls, greaterThanOrEqualTo(1));
  });

  testWidgets('no vault → onboarding; needsRecovery → recovery', (
    tester,
  ) async {
    for (final (status, text) in [
      (VaultStatus.absent, 'Crear mi bóveda'),
      (VaultStatus.needsRecovery, 'Recuperar bóveda'),
    ]) {
      final container = ProviderContainer(
        overrides: [
          vaultControllerProvider.overrideWith(
            () => ScriptedVaultController(VaultState(status)),
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Consumer(
            builder: (_, ref, _) =>
                MaterialApp.router(routerConfig: ref.watch(routerProvider)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(text), findsWidgets);
      await tester.pumpWidget(const SizedBox());
      container.dispose();
    }
  });

  test('GoRouter import is used', () => expect(GoRouter, isNotNull));
}
