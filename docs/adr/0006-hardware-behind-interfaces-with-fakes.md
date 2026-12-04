# 6. Hardware behind interfaces with fakes

- Status: Accepted
- Date: 2026-12-04
- Author: [danielyatacoblas](https://github.com/danielyatacoblas)

## Context

Cofre depends on hardware and OS services that do not exist in `flutter test`
on a laptop or a CI runner: Keystore/Keychain, biometric prompts, camera and
document scanner, ML Kit OCR, NFC, `FLAG_SECURE` and system file dialogs.
The security-critical paths (invalidated key, cancelled prompt, lockout,
recovery) are exactly the ones that are hard to reproduce on a real phone.

A demo build for screenshots and video also needs biometrics that always
succeed and a receipt photo on an emulator without a camera.

## Decision

Every hardware dependency is an `abstract interface class` in
`lib/core/platform/`, with one real implementation next to it and a fake for
tests:

| Interface | Real implementation | Test / demo double |
|---|---|---|
| `KeyVault` | `SecureStorageKeyVault` | `FakeKeyVault` (`invalidate()`, `cancelNext`, read counter), `DemoKeyVault` |
| `BiometricGate` | `LocalAuthBiometricGate` | `FakeBiometricGate` (configurable `deviceSecure`, strength, `AuthResult`), `DemoBiometricGate` |
| `TextRecognizer` | `MlKitTextRecognizer` | `FakeRecognizer` (`test/features/receipts/receipt_pipeline_test.dart`) |
| `ReceiptCapture` | `DeviceReceiptCapture` | `FakeCapture` (`receipt_screens_test.dart`), `DemoReceiptCapture` (bundled synthetic photo) |
| `NfcTagService` | `NfcManagerTagService` | `FakeNfcService` (`test/support/fake_nfc.dart`) |
| `SecureScreen` | `MethodChannelSecureScreen` | none; the real class is a no-op on `MissingPluginException` |
| `FileGateway` | `SystemFileGateway` | `FakeFiles` (`test/features/settings/settings_screens_test.dart`) |

Rules:

- Interfaces expose domain results, not plugin types: `AuthResult`,
  `AuthCapabilities`, `OcrResult`, `NfcState`, `CaptureSource`, raw
  `Uint8List` keys.
- Platform errors are translated at the boundary into typed exceptions
  (`KeyInvalidatedException`, `KeyAccessCancelledException`,
  `KeyAccessLockedOutException`, `NfcTagException`).
- Implementations are injected through Riverpod providers
  ([ADR 0005](0005-riverpod-for-state-and-dependency-injection.md)) or
  constructor parameters (`VaultService(keyVault:, gate:, opener:)`).
  `DatabaseOpener` lets tests replace `AppDatabase.openEncrypted`.
- Fakes live in `test/support/`; demo doubles live in `lib/app/demo.dart` and
  are wired only when `kDemoMode` (`--dart-define=COFRE_DEMO=true`) is set.
- What the fakes cannot prove is covered by integration tests on a device:
  sqlite3mc on Android, and the real Keystore plus fingerprint path.

## Alternatives considered

- **Mocking plugin method channels** (`TestDefaultBinaryMessenger`). Tests
  the real Dart plugin code, but couples tests to each plugin's channel
  protocol, which changes between versions. Rejected as the main approach.
- **Mocking libraries (`mockito`, `mocktail`).** Less hand-written code.
  Rejected: hand-written fakes with state (`invalidate()`, `cancelNext`) read
  better in security tests than stubbed call sequences. `mocktail` is still
  listed in `dev_dependencies` but no test uses it.
- **Device-only testing.** Highest fidelity. Rejected as the main layer: slow,
  hard to automate, and some cases (fingerprint change mid-session, lockout)
  are tedious or impossible to trigger on demand.

## Consequences

Positive:

- The whole app runs and is tested on a laptop: 159 tests with
  `flutter test`, 145 on Ubuntu CI without goldens (2026-12-04).
- Edge cases are cheap to test: invalidated key, cancelled prompt, lockout,
  device without a screen lock, lock during unlock.
- Missing hardware is a first-class state, not a crash (`NfcState.unsupported`,
  `availableSources` without the document scanner).
- The demo build reuses the real screens and the real OCR with simulated
  biometrics.

Negative:

- Fakes can drift from real behaviour. The mapping in
  `SecureStorageKeyVault.readKey` from `PlatformException` text to typed
  exceptions is not exercised by `FakeKeyVault`; only device tests cover it.
- Real implementations are thin but untested in unit tests; device coverage
  is 4 integration tests (4 / 4 passing on an Android 17, API 37, x86_64
  emulator, 2026-12-03), and the fingerprint test needs the host to drive the
  emulator sensor.
- The demo doubles ship in the same codebase. A build with `COFRE_DEMO=true`
  keeps the key in memory and always authenticates; it must never be
  released.
- Each new hardware feature costs an interface, a real class, a fake and a
  provider.
