# 1. Local-first, no network permission

- Status: Accepted
- Date: 2026-12-04
- Author: [danielyatacoblas](https://github.com/danielyatacoblas)

## Context

Cofre stores personal spending: amounts, merchants, dates and optionally
photos of receipts. This data reveals where a person lives, shops and spends
time. Most expense apps sync it to a server, which adds an account, a privacy
policy that users rarely read, a breach surface and running costs.

The target user wants to track expenses without trusting a third party. The
app is also a portfolio piece run by one developer with no backend budget.

Some dependencies pull in network code. ML Kit brings Google's
`datatransport` library, which declares `INTERNET` and
`ACCESS_NETWORK_STATE` for usage logging.

## Decision

Cofre is local-first with no network at all:

- All data lives in one encrypted SQLite file under the app's support
  directory (`<applicationSupport>/vault/vault.db`), see
  [ADR 0002](0002-whole-database-encryption-sqlite3mc.md).
- The release manifest (`android/app/src/main/AndroidManifest.xml`) removes
  `INTERNET` and `ACCESS_NETWORK_STATE` with `tools:node="remove"`, so merged
  library manifests cannot add them back. The `debug` and `profile` manifests
  keep `INTERNET` for the Flutter tooling.
- No HTTP client is a direct dependency, and there is no analytics or crash
  reporting SDK.
- OCR runs on the device ([ADR 0004](0004-on-device-ocr-with-rule-based-parser.md)).
- Moving data between phones is manual: an encrypted `.cofre` file that the
  user saves and opens through the system file dialog (`FileGateway`). Cofre
  never picks a destination itself.
- Android system backups are disabled (`android:allowBackup="false"` plus
  `backup_rules` and `data_extraction_rules`), so the database does not end
  up in a cloud backup by default.

## Alternatives considered

- **Cloud sync with end-to-end encryption.** Gives multi-device use and
  automatic backup. Rejected: needs a server, accounts, key distribution
  between devices and ongoing cost. It also makes the "nothing leaves the
  phone" claim harder to verify for a user.
- **Optional sync to the user's own cloud drive.** Less infrastructure, but
  still needs `INTERNET` and OAuth, and the encrypted file would be exposed to
  offline attacks on the recovery phrase or export password. Rejected for the
  first version; manual `.cofre` export covers the need.
- **Keep `INTERNET` and rely on not calling the network.** Simpler build.
  Rejected: a transitive library could still send data, and the permission is
  what a user or reviewer can actually check.

## Consequences

Positive:

- The privacy claim is checkable from the merged manifest of the release APK.
- No server, no account, no running cost, nothing to breach remotely.
- The app works offline everywhere by construction.

Negative:

- No automatic backup. Losing the phone and the recovery phrase, without a
  `.cofre` export, loses the data.
- No multi-device use; moving to a new phone is a manual export and import.
- No crash reporting or usage metrics. Unlock and OCR timings are recorded
  locally (`MetricsRepository`) and only visible on the diagnostics screen.
- Any future feature that needs the network (exchange rates, bank import)
  requires superseding this ADR.
- The guarantee is Android-specific. iOS has no equivalent permission; there
  it rests on the absence of network code.
