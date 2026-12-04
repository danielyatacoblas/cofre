import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:path_provider/path_provider.dart';

import '../core/crypto/kdf.dart';
import '../core/db/database.dart';
import '../core/platform/biometric_gate.dart';
import '../core/platform/key_vault.dart';
import '../core/platform/receipt_capture.dart';
import '../core/platform/secure_screen.dart';
import '../features/ledger/data/ledger_repository.dart';
import '../features/ledger/data/seed.dart';
import '../features/nfc/data/nfc_repository.dart';
import '../features/vault/domain/vault_service.dart';
import '../features/receipts/presentation/receipt_providers.dart';
import '../features/vault/presentation/vault_controller.dart';

/// Demo build for screenshots and the portfolio video:
/// `flutter run --dart-define=COFRE_DEMO=true`.
///
/// It starts from a fresh vault filled with fictional data, simulates
/// biometrics and allows screenshots. Never ship it: the key lives only in
/// memory and authentication always succeeds.
const bool kDemoMode = bool.fromEnvironment('COFRE_DEMO');

class DemoKeyVault implements KeyVault {
  Uint8List? _key;

  @override
  bool get authOnRead => true;

  @override
  Future<Uint8List?> readKey() async =>
      _key == null ? null : Uint8List.fromList(_key!);

  @override
  Future<void> writeKey(Uint8List key) async => _key = Uint8List.fromList(key);

  @override
  Future<void> deleteKey() async => _key = null;
}

class DemoBiometricGate implements BiometricGate {
  @override
  Future<AuthCapabilities> capabilities() async => const AuthCapabilities(
    deviceSecure: true,
    biometricStrength: BiometricStrength.strong,
    biometricTypes: ['fingerprint'],
  );

  @override
  Future<AuthResult> authenticate(String reason) async => AuthResult.success;
}

/// Wipes any previous demo vault and returns the provider overrides. The
/// vault itself is created from the onboarding screen.
Future<List<Override>> prepareDemo() async {
  await MethodChannelSecureScreen().setSecure(false);
  final base = await getApplicationSupportDirectory();
  final dir = Directory('${base.path}${Platform.pathSeparator}vault-demo');
  if (await dir.exists()) await dir.delete(recursive: true);
  return [
    keyVaultProvider.overrideWithValue(DemoKeyVault()),
    biometricGateProvider.overrideWithValue(DemoBiometricGate()),
    vaultDirectoryProvider.overrideWith((ref) async => dir),
    vaultServiceProvider.overrideWith(
      (ref) async => VaultService(
        directory: dir,
        keyVault: ref.watch(keyVaultProvider),
        gate: ref.watch(biometricGateProvider),
        kdf: KdfParams.testing,
      ),
    ),
    demoOnboardingProvider.overrideWithValue(true),
    receiptCaptureProvider.overrideWithValue(DemoReceiptCapture()),
  ];
}

/// Fills an empty demo vault the first time it opens.
Future<void> seedDemoOnce(AppDatabase db) async {
  final any = await (db.select(db.transactions)..limit(1)).get();
  if (any.isEmpty) await seedDemoExtras(db, now: DateTime.now());
}

/// Every capture source returns the bundled synthetic receipt photo, so the
/// real on-device OCR runs on an emulator without a camera.
class DemoReceiptCapture implements ReceiptCapture {
  @override
  List<CaptureSource> get availableSources => CaptureSource.values;

  @override
  Future<Uint8List?> capture(CaptureSource source) async {
    final data = await rootBundle.load('assets/demo/receipt.jpg');
    return data.buffer.asUint8List();
  }
}

/// Demo ledger plus a few scanned and NFC expenses and two tag templates.
Future<void> seedDemoExtras(AppDatabase db, {required DateTime now}) async {
  await seedDemoData(db, now: now);
  final ledger = LedgerRepository(db);
  final cats = {for (final c in await ledger.categories()) c.name: c.id};
  final account = (await ledger.watchAccounts().first).first.id;
  final nfc = NfcRepository(db, clock: () => now);
  await nfc.create(
    name: 'Café de la mañana',
    accountId: account,
    categoryId: cats['Comida']!,
    amountCents: 850,
    merchant: 'Cafetería La Esquina',
  );
  await nfc.create(
    name: 'Taxi a la oficina',
    accountId: account,
    categoryId: cats['Transporte']!,
    amountCents: 1500,
    merchant: 'Taxi App',
  );
  final today = DateTime(now.year, now.month, now.day, 8, 15);
  await ledger.addTransaction(
    accountId: account,
    categoryId: cats['Comida']!,
    amountCents: 850,
    date: today,
    merchant: 'Cafetería La Esquina',
    source: TxSource.nfc,
  );
  await ledger.addTransaction(
    accountId: account,
    categoryId: cats['Supermercado']!,
    amountCents: 12790,
    date: today.add(const Duration(hours: 10)),
    merchant: 'Market Central',
    source: TxSource.ocr,
  );
  await ledger.addTransaction(
    accountId: account,
    categoryId: cats['Salud']!,
    amountCents: 2390,
    date: today.add(const Duration(hours: 6)),
    merchant: 'Botica Bienestar',
    source: TxSource.ocr,
  );
}
