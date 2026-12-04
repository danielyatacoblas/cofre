# Changelog

All notable changes to Cofre are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [0.1.0] - 2026-12-04

First public release. Android only.

### Added
- Encrypted vault: the whole SQLite database is encrypted with SQLite3MultipleCiphers (`chacha20`); the key is released by Android Keystore after biometric or PIN authentication.
- 16-word recovery phrase (Argon2id + AES-256-GCM) to recover access after a new fingerprint or phone.
- Ledger: accounts, categories, income and expenses, filters, monthly balance.
- Analytics and budgets: category rings, per-category limits, warning at 80 %, over-budget alerts.
- Receipt scan: document scanner or camera, EXIF stripped, on-device ML Kit OCR, rule-based parser for total, date and merchant, review screen.
- NFC tags: write and tap your own NDEF tags to log habitual expenses; bank cards are never read.
- Encrypted `.cofre` backup export and import; CSV export behind a warning.
- Diagnostics screen with detected hardware and real latencies.
- Dark design system with the Sora font, onboarding slides and demo mode (`--dart-define=COFRE_DEMO=true`).
- CI on GitHub Actions: analyze, tests and release APK build.

### Security
- No `INTERNET` permission in the release manifest; system backups excluded; screenshots blocked; auto-lock in the background.

### Fixed before release
- Duplicate `GlobalKey` in the navigation shell after lock and unlock.
- R8 removed ML Kit classes in release builds, so OCR crashed only in release.
- Receipt parser chose the cash amount instead of the total on column-split OCR output.

[0.1.0]: https://github.com/danielyatacoblas/cofre/releases/tag/v0.1.0
