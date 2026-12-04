# Changelog

All notable changes to Cofre are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [0.3.0] - 2026-12-04

Polish: accessibility, haptics, empty states and an app icon.

### Added
- Accessibility: every tappable control is at least 48 dp; icon-only buttons have Spanish labels; TalkBack reads amounts as words ("3233 soles con 66 céntimos") and the balance once, with its final value; decorative illustrations are hidden from screen readers.
- Text scaling to 200 % without overflow on a 360 × 690 screen, checked by tests, plus Flutter's tap-target, label and text-contrast guideline tests in both themes.
- Haptic feedback when an expense, budget or tag template is saved, an NFC tap is logged and the vault opens, and an error vibration on a failed unlock, failed OCR or wrong recovery phrase. *Ajustes → Vibración* turns it off.
- Illustrated empty and error states (empty month, filters with no results, no budgets, no NFC templates, analytics with no data, a receipt with no readable text) with an action to continue.
- App icon: a padlock on the brand lime, with Android adaptive and themed icons and every iOS size.
- `tool/capture_demo.py --flow` records the main flow from the demo build for the README video.

### Changed
- The app's copy says the vault opens with a fingerprint or face. Android requires biometrics for the key, so a PIN alone never opened it.
- Framework labels (back, menus, date picker) are in Spanish.
- A photo with no readable text shows an error state with *Registrar a mano* and *Intentar de nuevo* instead of an empty review screen.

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

[0.3.0]: https://github.com/danielyatacoblas/cofre/releases/tag/v0.3.0
[0.2.0]: https://github.com/danielyatacoblas/cofre/releases/tag/v0.2.0
[0.1.0]: https://github.com/danielyatacoblas/cofre/releases/tag/v0.1.0
