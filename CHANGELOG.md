# Changelog

All notable changes to Cofre are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [0.2.0] - 2026-12-04

Light and dark themes.

### Added
- Light theme and a "follow the system" mode next to the dark theme. Choose it in *Ajustes → Apariencia* (Sistema, Claro, Oscuro).
- The choice is stored outside the encrypted vault and loaded before the app starts, so the lock screen already uses it.
- Animated transition between themes.
- Colour tokens per theme in the design system (`CofrePalette`, a `ThemeExtension`).
- Contrast test: WCAG 2.x ratios checked for both palettes (body text 4.5:1 or more).
- Light and dark goldens for every golden scene.
- `tool/capture_demo.py` captures screenshots and a video from the demo build on an emulator; `tool/make_themes.py` builds the light/dark comparison image.

### Changed
- The balance card gradient ends in periwinkle `#665ADE`: white text on the previous lavender end was 2.41:1.
- Receipt review and diagnostics use the palette's warning and positive colours instead of fixed Material colours.
- Authorship is credited to the GitHub handle [danielyatacoblas](https://github.com/danielyatacoblas).

## [0.1.0] - 2026-12-04

First public release. Android only.

### Added
- Encrypted vault: the whole SQLite database is encrypted with SQLite3MultipleCiphers (`chacha20`); the key is released by Android Keystore after biometric authentication.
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

[0.2.0]: https://github.com/danielyatacoblas/cofre/releases/tag/v0.2.0
[0.1.0]: https://github.com/danielyatacoblas/cofre/releases/tag/v0.1.0
