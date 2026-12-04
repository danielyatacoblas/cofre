# Cofre architecture

Cofre is a local-first expense tracker for Android (iOS code paths exist but
are secondary). All data lives in one encrypted SQLite file on the phone. The
app has no network access, no account and no server.

This document describes how the code is organised and why. Design decisions
are recorded as ADRs in [`docs/adr/`](adr/README.md).

- Author: [danielyatacoblas](https://github.com/danielyatacoblas)
- Last reviewed: 2026-12-04
- Stack versions: see README section "7. Architecture & tech"

## 1. Folder layout

```
lib/
  main.dart              ProviderScope, production overrides (onVaultOpenedProvider)
  app/
    app.dart             CofreApp: MaterialApp.router, auto-lock on hide/pause, DeepLinks
    router.dart          routerProvider: go_router with the vault unlock guard
    routes.dart          appRoutes (screens behind the guard)
    deep_links.dart      DeepLinks: cofre://gasto?t=<uuid> -> in-app route
    demo.dart            kDemoMode (COFRE_DEMO), demo KeyVault/BiometricGate/capture
  core/
    crypto/              kdf.dart, key_wrap.dart, recovery_phrase.dart,
                         cofre_archive.dart, secure_random.dart
    db/                  database.dart (AppDatabase), tables.dart, database.g.dart
    platform/            hardware interfaces + real implementations
    design/, format/     design system, money formatting
  features/
    vault/      domain/ (VaultService)  presentation/ (VaultController, screens)
    ledger/     data/ (LedgerRepository, seed)  domain/ (models)  presentation/
    receipts/   data/ (ReceiptRepository)  domain/ (ReceiptService, ReceiptParser,
                image_sanitizer)  presentation/ (scan, review)
    nfc/        data/ (NfcRepository)  domain/ (nfc_uri)  presentation/
    insights/   presentation/ (home_screen)
    settings/   data/ (MetricsRepository)  domain/ (BackupService, diagnostics)
                presentation/ (settings, backup, diagnostics)
test/                    unit, widget, router and golden tests; test/support/ fakes
integration_test/        device tests (encrypted DB, UI flow, recovery, real fingerprint)
test_fixtures/receipts/  20 synthetic OCR texts + one ML Kit output, expected.json
```

Each feature follows the same three layers. Not every feature needs all three:
`insights` only reads ledger providers, and `vault` has no repository because
its persistence is two files and a Keystore entry.

## 2. Layers

| Layer | Contents | Depends on | Examples |
|---|---|---|---|
| Presentation | Screens, `Notifier`s, Riverpod providers | domain, data, `core/platform` interfaces | `VaultController`, `UnlockScreen`, `ledger_providers.dart`, `ReviewScreen` |
| Domain | Services, parsers, models, typed exceptions. No Riverpod, no widgets | `core/crypto`, `core/db`, `core/platform` interfaces | `VaultService`, `ReceiptService`, `ReceiptParser`, `BackupService`, `ledger_models.dart` |
| Data | Repositories over drift: queries, writes, streams | `core/db` | `LedgerRepository`, `ReceiptRepository`, `NfcRepository`, `MetricsRepository` |
| Core | Crypto primitives, database, hardware interfaces, design system | packages only | `AppDatabase`, `WrappedKey`, `KeyVault`, `BiometricGate` |

Rules the code follows:

- Domain and data classes take their dependencies through the constructor
  (`VaultService(directory:, keyVault:, gate:, opener:, kdf:)`,
  `LedgerRepository(db)`). They never read providers.
- Providers are declared next to the presentation code that owns them
  (`vault_controller.dart`, `ledger_providers.dart`, `receipt_providers.dart`,
  `nfc_providers.dart`, `backup_providers.dart`). There is no global service
  locator.
- Hardware is only reached through the interfaces in `lib/core/platform/`
  ([ADR 0006](adr/0006-hardware-behind-interfaces-with-fakes.md)).

Known deviations, kept on purpose because they are small:

- `VaultService` imports `PlatformException` from `flutter/services.dart` to map
  a Keystore refusal to `DeviceNotSecureException`, so the domain layer is not
  pure Dart.
- `ReviewScreen` reads `databaseProvider` directly to wrap two repository calls
  (`ReceiptRepository.save` and `LedgerRepository.addTransaction`) in one
  `db.transaction`. A use-case class would remove this, but there is only one
  such flow today.
- Ledger screens call `LedgerRepository` methods directly from widget callbacks
  (`tx_form_screen.dart`). There is no per-screen controller because the writes
  are single calls and the reads are streams.

```mermaid
flowchart TB
  subgraph Presentation
    S[Screens<br/>UnlockScreen, TxFormScreen, ReviewScreen, HomeScreen]
    VC[VaultController<br/>Notifier&lt;VaultState&gt;]
    P[Providers<br/>accountsProvider, transactionsProvider,<br/>monthSummaryProvider, budgetsProvider]
    R[routerProvider<br/>go_router redirect]
  end
  subgraph Domain
    VS[VaultService]
    RS[ReceiptService + ReceiptParser]
    BS[BackupService]
  end
  subgraph Data
    LR[LedgerRepository]
    RR[ReceiptRepository]
    NR[NfcRepository]
  end
  subgraph Core
    DB[(AppDatabase<br/>drift + SQLite3MultipleCiphers)]
    CR[crypto<br/>WrappedKey, KdfParams, RecoveryPhrase]
    HW[platform interfaces<br/>KeyVault, BiometricGate, TextRecognizer,<br/>ReceiptCapture, NfcTagService, SecureScreen, FileGateway]
  end
  S -- user action --> VC
  S -- write --> LR
  S --> RS
  VC --> VS
  VS --> HW
  VS --> CR
  VS -- openEncrypted --> DB
  RS --> HW
  BS --> CR
  BS --> HW
  LR --> DB
  RR --> DB
  NR --> DB
  DB -- drift .watch() stream --> P
  P -- ref.watch --> S
  VC -- status --> R
  R -- redirect --> S
```

## 3. Data flow

Data moves in one direction:

```
UI event -> controller/notifier or repository call -> drift write
         -> drift query stream emits -> StreamProvider -> ref.watch -> UI rebuild
```

Example, adding an expense:

1. `TxFormScreen` calls `ref.read(ledgerRepositoryProvider).addTransaction(...)`.
2. `LedgerRepository.addTransaction` inserts into `transactions` through drift.
3. drift invalidates every query stream that reads that table:
   `watchTransactions`, `watchMonthSummary`, `watchBudgets`.
4. `transactionsProvider`, `monthSummaryProvider` and `budgetsProvider`
   (`StreamProvider`s in `ledger_providers.dart`) emit new values.
5. `HomeScreen`, `TransactionsScreen` and `BudgetsScreen` rebuild.

No screen keeps its own copy of ledger data and no code refreshes a list by
hand. `watchBudgets` is the only stream built manually (a `StreamController`
that recomputes on table updates) because it joins budgets, categories and
sums.

Vault state follows the same idea at a higher level. `VaultController`
(`lib/features/vault/presentation/vault_controller.dart`) is a
`Notifier<VaultState>` with five states:

```
loading -> absent        (no vault.meta.json)        -> create()  -> unlocked
loading -> locked        (vault exists)              -> unlock()  -> unlocked
locked  -> needsRecovery (KeyInvalidatedException)   -> recover() -> unlocked
unlocked -> locked       (lock(): app hidden/paused, or the lock button)
```

`databaseProvider` selects `VaultState.db` and throws `StateError('Vault is
locked')` when it is null. Every repository provider watches it, so locking
the vault disposes all repositories and streams at once.

`routerProvider` (`lib/app/router.dart`) listens to `VaultStatus` through
`_VaultListenable` and redirects:

| Status | Redirect |
|---|---|
| `loading` | `/loading?from=<requested location>` |
| `absent` | `/onboarding` |
| `needsRecovery` | `/recover` |
| `locked` | `/unlock?from=<requested location>` (stays on `/unlock` or `/recover`) |
| `unlocked` | back to `from`, or `/` |

This is how an NFC deep link (`cofre://gasto?t=<uuid>`, handled by
`DeepLinks.handle`) survives a cold start: the target route is carried in
`from` until the vault opens. Each link gets a fresh `Uuid().v4()` nonce in
the route so a tag read is used once. Routes built from `state.extra`
(`/scan/review`) are not remembered, because `extra` is lost across a
redirect.

## 4. Dependency injection

Riverpod providers are the only DI mechanism
([ADR 0005](adr/0005-riverpod-for-state-and-dependency-injection.md)).
Infrastructure providers return the real implementation by default:

| Provider | Default |
|---|---|
| `keyVaultProvider` | `SecureStorageKeyVault()` |
| `biometricGateProvider` | `LocalAuthBiometricGate()` |
| `vaultDirectoryProvider` | `<applicationSupport>/vault` |
| `vaultServiceProvider` | `VaultService` built from the three above |
| `onVaultOpenedProvider` | no-op hook `(db, ms) => Future.value()` |
| `textRecognizerProvider` | `MlKitTextRecognizer()` |
| `receiptCaptureProvider` | `DeviceReceiptCapture()` |
| `nfcTagServiceProvider` | `NfcManagerTagService` |
| `fileGatewayProvider` | `SystemFileGateway()` |
| `secureScreenProvider` | `MethodChannelSecureScreen()` |

Three places override them:

- **Production** (`lib/main.dart`): overrides `onVaultOpenedProvider` to seed
  default accounts and categories (`seedDefaults`), record `unlock_ms` and `cold_start_ms`
  in `MetricsRepository`. The vault feature does not import the ledger or
  settings features; the hook keeps that dependency in `main.dart`.
- **Demo build** (`lib/app/demo.dart`, `--dart-define=COFRE_DEMO=true`):
  `prepareDemo()` returns overrides with `DemoKeyVault` (key in memory),
  `DemoBiometricGate` (always succeeds), a separate `vault-demo` directory,
  `KdfParams.testing`, `demoOnboardingProvider = true` and
  `DemoReceiptCapture` (bundled synthetic receipt photo, real on-device OCR).
  It also allows screenshots. It must never ship.
- **Tests**: `ProviderContainer(overrides: [...])` or `ProviderScope` with
  fakes from `test/support/fakes.dart`, `test/support/fake_nfc.dart` and a few
  per-file fakes (`FakeRecognizer`, `FakeCapture`, `FakeFiles`).
  `test/support/harness.dart` provides `openTestDb` (an in-memory
  `AppDatabase.memory()` seeded with demo data), `dbOverrides(db)` (overrides
  `databaseProvider` and fixes `selectedMonthProvider` to 2026-12) and
  `pumpScreen` (pumps a screen inside a router).

## 5. Repository pattern

Repositories in `features/*/data/` own all SQL for their tables. Each takes an
`AppDatabase` in its constructor and exposes:

- `watchX()` methods returning drift `Stream`s, consumed by `StreamProvider`s;
- `Future` methods for writes and one-off reads (`addTransaction`,
  `setBudget`, `accountBalance`, `transactions(filter)`).

One exception: the CSV export (`transactionsCsv` in
`features/settings/domain/backup_service.dart`) runs its own SQL join over
`transactions` instead of going through `LedgerRepository`.

Amounts are integer cents everywhere (`amountCents`, `limitCents`,
`openingBalanceCents`). Expenses are stored signed; `LedgerRepository._signed`
derives the sign from the category kind.

Repositories do not know about encryption. They receive an already-open
`AppDatabase`, which is why the same repository code runs against
`AppDatabase.memory()` in tests and `AppDatabase.openEncrypted` in the app.

## 6. Error handling

**Typed exceptions in domain and core, user messages in presentation.**
Domain code throws small exception classes; the controller or screen maps
them to Spanish user messages and a state:

| Exception (origin) | Mapped in | Result |
|---|---|---|
| `DeviceNotSecureException` (`VaultService.create`) | `VaultController.create` | stays `absent`, asks the user to set a screen lock |
| `KeyInvalidatedException` (`SecureStorageKeyVault.readKey`, or `VaultService.unlock` on a missing key / `DatabaseKeyException`) | `VaultController._unlock` | `needsRecovery`, router goes to `/recover` |
| `KeyAccessCancelledException` (`readKey`) | `VaultController._unlock` | `locked`, "Cancelado." |
| `KeyAccessLockedOutException` (`readKey`) | `VaultController._unlock` | `locked`, "too many attempts" |
| `AuthFailedException(AuthResult)` (`VaultService.unlock`) | `VaultController._unlock` | `locked`, message per `AuthResult` |
| `WrongPassphraseException` (`WrappedKey.unwrap`, `CofreArchive`) | `VaultController.recover` returns `false`; `BackupScreen` shows a message | user retries |
| `CorruptArchiveException` (`CofreArchive.open`) | `BackupScreen` | import rejected, vault untouched |
| `UnreadableImageException` (`ReceiptService.process`) | `ScanScreen._fail` | message plus "you can enter the expense by hand" |
| `NfcTagException` (`NfcTagService`) | `NfcScreen`, `NfcTemplateForm` | message, no write |

`SecureStorageKeyVault.readKey` turns platform errors into these types by
inspecting the `PlatformException` code and message ("cancel", "lockout"). Any
other read failure is treated as an invalidated key. This is a heuristic over
plugin error strings and is the most fragile mapping in the app.

Failures never leave partial state:

- `VaultService.create` deletes the database files if any step fails, and
  `deleteDatabaseFiles` also removes `-journal`, `-wal` and `-shm` side files.
- `VaultService.writeMeta` writes to `vault.meta.json.tmp` and renames.
- `BackupService.replaceVault` stages files before storing the key; if the
  user cancels the biometric prompt, the staged files are removed.
- `VaultController` keeps a `_generation` counter. `lock()` bumps it; an
  unlock that completes after a lock closes the database it just opened and
  stays locked. `_unlocking` deduplicates concurrent `unlock()` calls.

**Parser confidence.** `ReceiptParser.parse` never throws. It returns a
`ParsedReceipt` with `totalConfidence`, `dateConfidence` and
`merchantConfidence` in `[0, 1]`. `ReviewScreen` flags a field when it is
missing or its confidence is below `lowConfidence = 0.6`, and the user always
confirms before saving ([ADR 0004](adr/0004-on-device-ocr-with-rule-based-parser.md)).

**Missing hardware.** The app degrades instead of failing:

| Missing | Behaviour |
|---|---|
| Screen lock | `create` refuses with `DeviceNotSecureException`; no vault without a lock |
| Keystore key unusable (new fingerprint, wiped entry, restore on another device) | `needsRecovery`; recovery phrase re-stores the DEK |
| NFC hardware or NFC off | `NfcTagService.state()` returns `unsupported` / `disabled`; the NFC screen offers in-app quick add |
| ML Kit document scanner (non-Android) | `DeviceReceiptCapture.availableSources` omits it; camera and gallery remain |
| OCR fails or image unreadable | error message; manual entry remains available |
| `FLAG_SECURE` channel (iOS, tests) | `MethodChannelSecureScreen` swallows `MissingPluginException` |
| SQLite3MultipleCiphers not linked | `AppDatabase.openEncrypted` throws `DatabaseKeyException` (`PRAGMA cipher` empty) instead of opening a plain file |

## 7. Unlock sequence

```mermaid
sequenceDiagram
  actor User
  participant UI as UnlockScreen
  participant VC as VaultController
  participant VS as VaultService
  participant BG as BiometricGate
  participant KV as SecureStorageKeyVault
  participant KS as Android Keystore / iOS Keychain
  participant DB as AppDatabase.openEncrypted

  User->>UI: open app (autoPrompt) or tap
  UI->>VC: unlock()
  Note over VC: dedupe via _unlocking,<br/>remember _generation
  VC->>VS: unlock()
  opt keyVault.authOnRead == false
    VS->>BG: authenticate(reason)
    BG-->>VS: AuthResult (else AuthFailedException)
  end
  VS->>KV: readKey()
  KV->>KS: read "cofre.dek.v1"
  KS->>User: system biometric prompt
  User-->>KS: fingerprint
  KS-->>KV: DEK (base64)
  KV-->>VS: Uint8List dek
  VS->>DB: openEncrypted(vault.db, dek)
  Note over DB: PRAGMA cipher (must exist)<br/>PRAGMA hexkey<br/>SELECT count(*) FROM sqlite_master
  DB-->>VS: AppDatabase
  VS->>VS: wipe(dek)
  VS-->>VC: OpenVault(db, unlockMs)
  VC->>VC: onVaultOpenedProvider(db, unlockMs)
  alt generation unchanged
    VC-->>UI: state = unlocked(db), router redirects to from or /
  else lock() ran during unlock
    VC->>DB: close(), stay locked
  end
```

`SecureStorageKeyVault.authOnRead` is `true`: the Keystore read itself shows
the system prompt, so `BiometricGate.authenticate` is not called on unlock in
the shipped app. The gate is still used for `capabilities()` when creating a
vault, and the `opt` branch exists for `KeyVault` implementations without
hardware-bound reads (one unit test uses `FakeKeyVault(authOnRead: false)`).

## 8. Security model

Summary; the threat table is in the README, section "Security & privacy".

- No network: release manifest removes `INTERNET` and `ACCESS_NETWORK_STATE`
  with `tools:node="remove"`
  ([ADR 0001](adr/0001-local-first-no-network.md)).
- Whole-database encryption with SQLite3MultipleCiphers, selected in
  `pubspec.yaml` (`hooks.user_defines.sqlite3.source: sqlite3mc`)
  ([ADR 0002](adr/0002-whole-database-encryption-sqlite3mc.md)).
- One random 256-bit DEK, wrapped twice: Keystore/Keychain behind user
  authentication, and Argon2id(recovery phrase) + AES-256-GCM in
  `vault.meta.json`
  ([ADR 0003](adr/0003-hardware-backed-key-with-biometrics-and-recovery-phrase.md)).
- On-device OCR, EXIF stripped before OCR, receipt photo stored only if the
  user asks ([ADR 0004](adr/0004-on-device-ocr-with-rule-based-parser.md)).
- Auto-lock: `CofreApp` locks on `onHide` / `onPause` unless
  `LockGuard.externalActivityInProgress` (camera, scanner, file picker).
- `FLAG_SECURE` on by default (`MainActivity.kt`); system backups disabled
  (`android:allowBackup="false"` plus backup and data-extraction rules).
- `.cofre` exports: AES-256-GCM over a ZIP of the vault files and the DEK, key
  from Argon2id with `KdfParams.export` (m=64 MiB, t=3), header as AAD, SHA-256
  of the ZIP checked after decryption, KDF parameters from the file bounded
  by `KdfParams.fromJson`.

Known limitations (from the README): the DEK is not rotated after an import
(`AppDatabase.rekey` exists but is unused); Dart strings cannot be wiped, so
the hex key passed to `PRAGMA hexkey` stays in memory while the vault is open;
`wipe()` on `Uint8List` copies is best effort.

## 9. Testing

Hardware fakes make the pyramid possible
([ADR 0006](adr/0006-hardware-behind-interfaces-with-fakes.md)).

| Level | Where | What | Runs on |
|---|---|---|---|
| Unit | `test/core/`, `test/features/*/*_test.dart` | KDF bounds, key wrap and tampering, encrypted DB (plain SQLite cannot read it, wrong key, rekey), `VaultService` and `VaultController` lifecycle (invalidated key, lock-during-unlock race), ledger and budgets, receipt parser over 20 synthetic receipts plus one ML Kit capture, EXIF stripping, NDEF codec, `.cofre` archive, CSV formula-injection guard | Any host |
| Widget / router | `test/features/*/*_screens_test.dart`, `test/app/router_test.dart` | Every screen with fakes and `openTestDb`; unlock guard and deep-link redirects | Any host |
| Golden | `test/goldens/*_golden_test.dart` (`@Tags(['golden'])`, see `dart_test.yaml`) | Screens at 360x690 and 430x932 | Windows only (rendered there) |
| Integration | `integration_test/app_flow_test.dart`, `integration_test/biometric_test.dart` | sqlite3mc on the device unreadable by plain SQLite; add an expense through the UI; create, lock, unlock, invalidated key, recovery; real Keystore and real fingerprint | Android device or emulator |

Counts as of 2026-12-04: 159 tests pass with `flutter test`; CI on Ubuntu runs
145 (`--exclude-tags golden`). Integration: 4 / 4 passing on an Android 17
(API 37) x86_64 emulator (2026-12-03). The fingerprint test needs the host to
drive the emulator sensor (`adb emu finger touch 1`); steps are in
[`integration_test/README.md`](../integration_test/README.md).
`integration_test` is not a dev dependency, because it breaks
`flutter build apk --release` on Flutter 3.50.1; it is added only to run
those tests.

The parser accuracy test (`receipt_parser_test.dart`) asserts at least 80%
correct totals and dates over the 20 synthetic fixtures. That is a regression
floor, not a measure of real-world accuracy.

## 10. Architecture decision records

| ADR | Title |
|---|---|
| [0001](adr/0001-local-first-no-network.md) | Local-first, no network permission |
| [0002](adr/0002-whole-database-encryption-sqlite3mc.md) | Whole-database encryption with SQLite3MultipleCiphers |
| [0003](adr/0003-hardware-backed-key-with-biometrics-and-recovery-phrase.md) | Hardware-backed key with biometrics and a recovery phrase |
| [0004](adr/0004-on-device-ocr-with-rule-based-parser.md) | On-device OCR with a rule-based parser |
| [0005](adr/0005-riverpod-for-state-and-dependency-injection.md) | Riverpod for state and dependency injection |
| [0006](adr/0006-hardware-behind-interfaces-with-fakes.md) | Hardware behind interfaces with fakes |
