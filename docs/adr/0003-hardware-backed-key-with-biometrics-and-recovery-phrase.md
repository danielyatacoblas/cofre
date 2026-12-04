# 3. Hardware-backed key with biometrics and a recovery phrase

- Status: Accepted
- Date: 2026-12-04
- Author: [danielyatacoblas](https://github.com/danielyatacoblas)

## Context

[ADR 0002](0002-whole-database-encryption-sqlite3mc.md) needs a 256-bit key
for the database. The key must:

- be unusable by someone holding the phone without the owner's
  authentication;
- open the vault in about a second, every time the app comes back from the
  background (the app locks on hide/pause);
- survive events that destroy hardware-bound keys: enrolling a new
  fingerprint, clearing the lock screen, restoring a backup on another phone.

A key derived from a user password on every unlock is slow (Argon2id) and
pushes users to weak passwords. A key held only in the Keystore is fast but is
lost for good when Android invalidates it.

## Decision

One random data-encryption key (DEK), stored twice under two independent
wrappers. Implemented in `VaultService`
(`lib/features/vault/domain/vault_service.dart`):

- **DEK**: `randomBytes(32)` from the OS CSPRNG, created once in
  `VaultService.create`. It never changes in the current version.
- **Copy 1, hardware**: `SecureStorageKeyVault`
  (`lib/core/platform/key_vault.dart`) stores the DEK under `cofre.dek.v1`
  with `flutter_secure_storage`:
  - Android: `AndroidOptions.biometric(enforceBiometrics: true,
    requireBiometricsPerOperation: true, resetOnError: false)`. The Keystore
    AES key that protects the entry requires user authentication on every
    read. `resetOnError: false` makes a broken key surface as an error instead
    of silently wiping storage.
  - iOS: `KeychainAccessibility.passcode` with
    `biometryCurrentSet | devicePasscode`; the item is not synced and not
    restored to another device.
  - `authOnRead` is `true`: the read itself shows the system prompt, so
    `VaultService.unlock` does not call `BiometricGate.authenticate` before it.
- **Copy 2, recovery phrase**: `WrappedKey.wrap` (`lib/core/crypto/key_wrap.dart`)
  derives a key-encryption key with Argon2id (`KdfParams.standard`: m=19456 KiB,
  t=2, p=1, the OWASP 2023 minimum; 16-byte random salt) and seals the DEK
  with AES-256-GCM (12-byte nonce, 16-byte tag). The result, with its KDF
  parameters, is stored in `vault.meta.json`. The phrase itself is never
  stored.
- **Recovery phrase**: `RecoveryPhrase.generate()`
  (`lib/core/crypto/recovery_phrase.dart`): 16 words from an original
  256-word Spanish list, one random byte per word, 128 bits of entropy. Input
  is normalised (case, accents, spacing). `toString()` is redacted.
- **Creation** requires a secure device: `BiometricGate.capabilities()` must
  report `deviceSecure`, and a Keystore refusal on write (for example API
  28-29 with only a PIN) becomes `DeviceNotSecureException`.
- **Recovery**: when copy 1 cannot be read, `KeyInvalidatedException` moves
  `VaultController` to `needsRecovery`. `VaultService.recover` unwraps copy 2,
  proves it opens the database, and writes it back to the Keystore under the
  current biometrics. A wrong phrase throws `WrongPassphraseException` (GCM tag
  check).
- `changePhrase` re-wraps the same DEK with a new phrase; the database is not
  re-encrypted.
- Key bytes are wiped with `wipe()` in `finally` blocks after use.

## Alternatives considered

- **Password-derived key on every unlock (no Keystore).** Portable and simple.
  Rejected: Argon2id with safe parameters costs noticeable time on each
  unlock, and frequent typing leads to short passwords.
- **Keystore only, no recovery.** Simplest. Rejected: a new fingerprint or a
  lock-screen reset would destroy the data permanently.
- **Keystore-held key-encryption key wrapping a DEK stored in a file.** Avoids
  `flutter_secure_storage`. Rejected for now: it reimplements what the plugin
  already does on top of the Keystore, with more native code to maintain.
- **BIP-39 English word list.** Standard and well known. Rejected: users are
  Spanish speakers, and a 256-word list maps one word to one byte, which keeps
  validation and parsing trivial. The trade-off is 16 words for 128 bits.
- **Store the recovery wrap in the Keystore too.** Rejected: it must survive
  exactly the events that wipe Keystore entries.

## Consequences

Positive:

- Unlock is one system biometric prompt plus opening the database; no KDF
  runs on the unlock path.
- A new fingerprint invalidates copy 1, never the data. This path is covered
  by `FakeKeyVault.invalidate()` in unit tests and by the
  create, lock, unlock, invalidate, recover integration test.
- The real Keystore and fingerprint path is tested on an emulator
  (`integration_test/biometric_test.dart`).
- KDF parameters are stored with each wrap and bounded on read
  (`KdfParams.fromJson`), so they can be raised later without breaking
  existing vaults or accepting hostile values.

Negative:

- The user must write down 16 words. Losing both the phrase and Keystore
  access loses the data; there is no reset.
- `SecureStorageKeyVault.readKey` classifies `PlatformException`s by matching
  "cancel" and "lockout" in the code and message. Any other error is treated
  as an invalidated key, which can send the user to recovery for an unrelated
  plugin error.
- The DEK is never rotated. A `.cofre` export contains the DEK, and an import
  keeps it (README known limitation). Changing the phrase does not change the
  DEK either.
- Dart strings cannot be wiped: the canonical phrase and the hex key passed to
  SQLite remain in memory until garbage collected. `wipe()` on byte arrays is
  best effort, since the Dart VM may have copied them.
- `enforceBiometrics: true` ties the Android path to biometric authentication;
  devices with only a PIN can fail to create the vault on older API levels.
