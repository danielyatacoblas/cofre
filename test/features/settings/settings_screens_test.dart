import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cofre/core/crypto/kdf.dart';
import 'package:cofre/core/crypto/recovery_phrase.dart';
import 'package:cofre/core/db/database.dart';
import 'package:cofre/core/platform/file_gateway.dart';
import 'package:cofre/core/platform/nfc_tag_service.dart';
import 'package:cofre/features/nfc/presentation/nfc_providers.dart';
import 'package:cofre/features/settings/data/metrics_repository.dart';
import 'package:cofre/features/settings/domain/backup_service.dart';
import 'package:cofre/features/settings/presentation/backup_providers.dart';
import 'package:cofre/features/settings/presentation/backup_screen.dart';
import 'package:cofre/features/settings/presentation/diagnostics_screen.dart';
import 'package:cofre/features/vault/domain/vault_service.dart';
import 'package:cofre/features/vault/presentation/change_phrase_screen.dart';
import 'package:cofre/features/vault/presentation/vault_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_nfc.dart';
import '../../support/fakes.dart';
import '../../support/harness.dart';

class FakeFiles implements FileGateway {
  final saved = <String, Uint8List>{};
  Uint8List? toPick;

  @override
  Future<bool> save(
    String fileName,
    Uint8List bytes, {
    String mimeType = 'application/octet-stream',
  }) async {
    saved[fileName] = bytes;
    return true;
  }

  @override
  Future<Uint8List?> pick() async => toPick;
}

void main() {
  late Directory dir;
  late FakeKeyVault keys;
  late VaultService vault;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cofre_settings');
    keys = FakeKeyVault();
    vault = VaultService(
      directory: dir,
      keyVault: keys,
      gate: FakeBiometricGate(),
      kdf: KdfParams.testing,
    );
  });
  tearDown(() async {
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  });

  Future<void> pump(
    WidgetTester tester,
    AppDatabase db,
    Widget screen,
    List<dynamic> extra,
  ) async {
    tester.view.physicalSize = const Size(430, 932) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [...dbOverrides(db), ...extra.cast()],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            routes: [
              GoRoute(path: '/', builder: (_, _) => const Text('HOME')),
              GoRoute(path: '/s', builder: (_, _) => screen),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final ctx = tester.element(find.text('HOME'));
    unawaited(GoRouter.of(ctx).push('/s'));
    await tester.pumpAndSettle();
  }

  /// Lets real async work (files, KDF) finish while pumping frames.
  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('CSV export asks for confirmation first', (tester) async {
    final db = await openTestDb(tester);
    final files = FakeFiles();
    await pump(tester, db, const BackupScreen(), [
      fileGatewayProvider.overrideWithValue(files),
    ]);
    await tester.tap(find.byKey(const Key('backup-csv')));
    await tester.pumpAndSettle();
    expect(find.text('Exportar CSV sin cifrar'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(files.saved, isEmpty);

    await tester.tap(find.byKey(const Key('backup-csv')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('csv-confirm')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    final name = files.saved.keys.single;
    expect(name, startsWith('cofre-movimientos-'));
    expect(name, endsWith('.csv'));
  });

  testWidgets('encrypted export enforces passphrase rules', (tester) async {
    final files = FakeFiles();
    final open = (await tester.runAsync(
      () => vault.create(RecoveryPhrase.generate()),
    ))!;
    addTearDown(() => tester.runAsync(open.db.close));
    await pump(tester, open.db, const BackupScreen(), [
      fileGatewayProvider.overrideWithValue(files),
      backupServiceProvider.overrideWith(
        (ref) async =>
            BackupService(vault: vault, keyVault: keys, kdf: KdfParams.testing),
      ),
    ]);
    await tester.tap(find.byKey(const Key('backup-export')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('pass-1')), 'corta');
    await tester.enterText(find.byKey(const Key('pass-2')), 'corta');
    await tester.tap(find.byKey(const Key('pass-ok')));
    await tester.pumpAndSettle();
    expect(find.text('Mínimo 10 caracteres'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('pass-1')), 'una-clave-larga');
    await tester.enterText(find.byKey(const Key('pass-2')), 'otra-clave-larga');
    await tester.tap(find.byKey(const Key('pass-ok')));
    await tester.pumpAndSettle();
    expect(find.text('Las contraseñas no coinciden'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('pass-2')), 'una-clave-larga');
    await tester.tap(find.byKey(const Key('pass-ok')));
    await settle(tester, () => files.saved.isNotEmpty);
    expect(files.saved.keys.single, endsWith('.cofre'));
  });

  testWidgets('change phrase requires the current one', (tester) async {
    final phrase = RecoveryPhrase.generate();
    final open = (await tester.runAsync(() => vault.create(phrase)))!;
    addTearDown(() => tester.runAsync(open.db.close));
    final next = RecoveryPhrase.generate();
    await pump(tester, open.db, ChangePhraseScreen(phraseFactory: () => next), [
      vaultServiceProvider.overrideWith((ref) async => vault),
    ]);
    await tester.enterText(
      find.byKey(const Key('change-current')),
      RecoveryPhrase.generate().canonical,
    );
    await tester.tap(find.byKey(const Key('change-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('change-wrote')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('change-apply')));
    await settle(
      tester,
      () => find.byKey(const Key('change-error')).evaluate().isNotEmpty,
    );
    expect(find.byKey(const Key('change-error')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('change-current')),
      phrase.canonical,
    );
    await tester.tap(find.byKey(const Key('change-next')));
    await tester.pumpAndSettle();
    expect(find.text('1. ${next.words.first}'), findsOneWidget);
    await tester.tap(find.byKey(const Key('change-wrote')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('change-apply')));
    await settle(tester, () => find.text('HOME').evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    await tester.runAsync(() async {
      await (await vault.recover(next)).db.close();
    });
  });

  testWidgets('diagnostics lists hardware and metrics', (tester) async {
    final db = await openTestDb(tester, demo: false);
    await tester.runAsync(() async {
      final m = MetricsRepository(db);
      for (final v in [40, 55, 61]) {
        await m.record('unlock_ms', v);
      }
    });
    await pump(tester, db, const DiagnosticsScreen(), [
      biometricGateProvider.overrideWithValue(FakeBiometricGate()),
      nfcTagServiceProvider.overrideWithValue(
        FakeNfcService(nfcState: NfcState.disabled),
      ),
    ]);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Fuerte'), findsOneWidget);
    expect(find.text('Apagado'), findsOneWidget);
    expect(find.text('Muestras: p50 55 ms · p95 61 ms · n=3'), findsOneWidget);
  });
}
