<div align="center">

# Cofre

**The expense notebook that never leaves your phone: encrypted, biometric, offline.**

[![CI](https://github.com/danielyatacoblas/cofre/actions/workflows/ci.yml/badge.svg)](https://github.com/danielyatacoblas/cofre/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/danielyatacoblas/cofre?include_prereleases&label=release)](https://github.com/danielyatacoblas/cofre/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Flutter 3.50](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter)](https://flutter.dev)
![Android 9+](https://img.shields.io/badge/Android-9%2B-3DDC84?logo=android&logoColor=white)
![No INTERNET permission](https://img.shields.io/badge/network-none-black)

![Cofre: lock screen, home and transactions](docs/showcase.png)

<img src="docs/media/demo.gif" alt="Demo: app icon, onboarding, unlock, new expense, receipt OCR, analytics" width="300">

[![Download APK (arm64)](https://img.shields.io/badge/Download_APK-arm64-F2E27A?style=for-the-badge&logo=android&logoColor=black&labelColor=0B0B0F)](https://github.com/danielyatacoblas/cofre/releases/latest/download/cofre-arm64-v8a.apk)

<img src="docs/qr-release.png" alt="QR code that downloads the arm64 APK" width="140"><br>
<sub>Scan to download the APK on your phone · <a href="https://github.com/danielyatacoblas/cofre/releases/latest">all downloads</a> · <a href="docs/media/demo.mp4">full demo video (MP4, 71 s)</a></sub>

</div>

> Portfolio project by [danielyatacoblas](https://github.com/danielyatacoblas). Every number in the screenshots and video is fictional.

**Contents:** [Problem](#2-the-problem) · [Purpose](#3-purpose--objective) · [Solution](#4-the-solution) · [Who it's for](#5-who-its-for) · [Value](#6-why-it-matters--value-proposition) · [Architecture](#7-architecture--tech) · [Quality](#8-quality) · [Try it](#9-try-it) · [Stores](#10-road-to-google-play--app-store) · [Roadmap](#11-roadmap) · [Gitflow](#branching-strategy-gitflow) · [License](#12-license-credits--author) · [Español](#resumen-en-español)

---

## 2. The problem

**Who:** people who want to know where their money goes but will not hand their finances to a third party.

**What they suffer today:**

- Most budgeting apps ask for the same trade: connect your bank account or upload your spending to their servers, and get charts back. People who distrust that trade, or whose bank is not supported, are left out.
- A large part of everyday spending (coffee, taxis, the corner store, the pharmacy) is paid in cash or by small transfers that never reach a bank feed. It has to be typed by hand, so people stop logging after a few days.
- The fallback is a notes app or a spreadsheet: no categories, no budgets, no warning before overspending, and nothing protected if the phone is lost or lent.
- Paper receipts pile up in wallets, and photos of them in the cloud carry location and device metadata.

No market statistics are quoted here: this README only states figures that have a source and a date.

## 3. Purpose & objective

**Purpose:** make private expense tracking as fast as the cloud apps, without any data leaving the device.

**Objective for v0.1.0:** a working Android app that proves four pieces together: an encrypted vault, biometric unlock with a recovery path, on-device receipt OCR and one-tap NFC logging.

**How success is measured** (targets for the next releases; measured values so far are in [Quality](#8-quality)):

| Metric | Target | How it is measured |
|---|---|---|
| Data that leaves the phone | Zero bytes | Release manifest has no `INTERNET` permission |
| Unlock to home screen | Under 1.5 s on a mid-range phone | `unlock_ms` metric in *Ajustes → Diagnóstico* |
| Log a scanned receipt | Under 10 s from camera to saved | `ocr_ms` metric plus a stopwatch on real receipts |
| Receipt total read correctly | 80 % of real receipts | A set of real, anonymised receipts (not collected yet) |
| Log a habitual expense by NFC | 1 tap, under 2 s | `nfc_ms` metric |
| Recover after a new fingerprint or phone | Always, with the phrase | Integration test *create → lock → unlock → invalidated key → recovery* |

## 4. The solution

Cofre is a private expense notebook. Every number lives in an encrypted vault on the phone that only your fingerprint or face opens, with a recovery phrase as the way back in. Snap a receipt and the expense fills itself in, read on the device. Tap your own NFC tag and your daily coffee is logged. No account, no cloud, no bank login.

| | | |
|---|---|---|
| ![Onboarding](docs/screens/onboarding.png) | ![Unlock](docs/screens/unlock.png) | ![Home](docs/screens/home.png) |
| **Onboarding:** three slides, then a 16-word recovery phrase you write down and confirm. | **Biometric vault:** fingerprint or face; auto-lock in the background; screenshots blocked by default. | **Home:** month balance, income vs. expenses, category rings, latest movements. |
| ![Receipt review](docs/screens/receipt-review.png) | ![Transactions](docs/screens/transactions.png) | ![Analytics](docs/screens/analytics.png) |
| **Receipt OCR:** document scanner or camera, EXIF stripped, text read on the device, review screen with confidence marks. | **Transactions:** filters by account and category, badges for receipt and NFC sources. | **Analytics & budgets:** spending rings, per-category limits, warning at 80 %, over-budget alerts. |

Also: **NFC tags** (write `cofre://gasto?t=<uuid>` to your own NDEF tag and tap to log), **encrypted backup** (`.cofre` export and import with a password; plain CSV only behind a warning) and **diagnostics** (detected hardware and real latencies).

### Accessible and polished

- **Accessibility:** every tappable control is at least 48 dp, icon buttons have Spanish labels, TalkBack reads amounts as words, and text scales to 200 % without cut-off text. Flutter's tap-target, label and contrast guidelines are checked by tests in both themes.
- **Haptics:** a light tap when you save or unlock, a distinct vibration on errors; *Ajustes → Vibración* turns it off.
- **Empty and error states** with an illustration and a next step, e.g. *Agregar gasto* on an empty month or *Registrar a mano* when a receipt can't be read.

### Light and dark

Light, dark or *follow the system*, chosen in *Ajustes → Apariencia* and applied from the lock screen on. Every text colour passes WCAG AA contrast in both themes, checked by `test/core/design/contrast_test.dart`.

![The home and analytics screens in the light and dark themes](docs/screens/themes.png)

<img src="docs/media/themes.gif" alt="Switching between the light and dark themes in Ajustes" width="260">

### Why these choices

- **Local-first.** Data that never leaves the phone cannot leak from a server or be sold. The app works on a plane, in a basement or without a data plan. The release build requests no `INTERNET` permission at all.
- **Biometrics backed by hardware.** The database key sits in Android Keystore / iOS Keychain and is released only after the user authenticates, on every unlock. A fingerprint is faster than a password, so people keep the lock on.
- **On-device OCR.** Google ML Kit reads the receipt on the phone, and a rule-based parser extracts total, date and merchant. No photo goes to a cloud OCR or an AI API. The photo is discarded unless the user asks to keep it, encrypted.
- **NFC for habits.** Repeated expenses (the morning coffee, the taxi to work) are the ones people forget. A sticker tag with a random ID turns them into one tap. Cofre only reads its own NDEF tags and never reads bank cards.

## 5. Who it's for

| Audience | Use case |
|---|---|
| Privacy-conscious professionals | Budgets and insights without sharing financial data with anyone. |
| Freelancers and field staff | Log out-of-pocket expenses on the spot by scanning the receipt; export an encrypted backup or a CSV for the accountant. |
| Households that pay a lot in cash | Track the daily cash spending that a bank-sync app never sees. |
| People with a habit to watch | One NFC tag on the desk or in the car logs the same expense in a tap and shows the monthly total. |
| Fintech teams, cooperatives, accountants | A starting point for an offline-first budgeting module to white-label (see the business model). |

## 6. Why it matters / value proposition

| You get | Because |
|---|---|
| Your data stays yours | The whole database is encrypted on the phone; the app has no network permission |
| Logging takes seconds | Receipt OCR and NFC tags replace typing |
| You see where money goes | Monthly balance, category rings, budgets with early warnings |
| Nothing breaks when life happens | A 16-word recovery phrase restores access after a new fingerprint or phone, plus encrypted `.cofre` backups |

### Costs

Running Cofre costs nothing: there are no servers, no cloud APIs and no accounts, and OCR runs on the phone. The only costs are publishing fees (Google Play US$25 once, Apple US$99 per year; sources and dates in [section 10](#10-road-to-google-play--app-store)).

### Possible business model (proposal, not validated)

These are hypotheses to test with users, not a plan in execution. No prices have been validated.

- **Freemium:** the core notebook free; a paid tier for several vaults, recurring expenses, multi-currency and advanced reports.
- **One-time payment:** a single "Pro" unlock, which suits a product with no servers to pay for every month.
- **B2B for accountants and small businesses:** a white-label build where clients scan receipts on their phone and hand an encrypted `.cofre` file to their accountant, with no shared cloud.

## 7. Architecture & tech

```mermaid
flowchart TD
  UI[Flutter screens + design system] --> ST[Riverpod providers]
  ST --> DOM[Domain: services, receipt parser, models]
  DOM --> REPO[drift repositories]
  DOM --> HW[Platform interfaces]
  REPO --> DB[(SQLite3MultipleCiphers<br/>encrypted database)]
  HW --> BIO[BiometricGate<br/>local_auth: capability check]
  HW --> KS[KeyVault<br/>Keystore read asks for biometrics]
  HW --> OCR[TextRecognizer<br/>ML Kit, on-device]
  HW --> CAP[ReceiptCapture<br/>doc scanner / camera]
  HW --> NFC[NfcTagService<br/>NDEF only]
  KS -- DEK after user auth --> DB
  RP[Recovery phrase<br/>Argon2id + AES-GCM] -- wrapped DEK --> DB
  DB --> EXP[.cofre export<br/>Argon2id + AES-GCM + SHA-256]
```

### Modules

| Module | Folder | Responsibility |
|---|---|---|
| App shell | `lib/app/` | Router with unlock guard, NFC deep links, demo mode, app entry |
| Design system | `lib/core/design/` | Tokens, theme, components, illustrations drawn in code |
| Crypto | `lib/core/crypto/` | Data key, Argon2id, AES-GCM key wrap, recovery phrase, `.cofre` archive |
| Database | `lib/core/db/` | drift tables and the encrypted SQLite3MultipleCiphers connection |
| Platform | `lib/core/platform/` | Interfaces over hardware: biometrics, Keystore, camera, OCR, NFC, files |
| Vault | `lib/features/vault/` | Create, unlock, lock, recover; onboarding and unlock screens |
| Ledger | `lib/features/ledger/` | Accounts, categories, transactions, budgets |
| Insights | `lib/features/insights/` | Home balance and category rings |
| Receipts | `lib/features/receipts/` | Capture, EXIF stripping, OCR, parser, review |
| NFC | `lib/features/nfc/` | Tag templates, NDEF writing, tap handling |
| Settings | `lib/features/settings/` | Backups, CSV export, diagnostics and metrics |

### Repository layout

```
lib/
  app/                router, unlock guard, deep links, demo mode
  core/
    crypto/           key wrapping, KDF, recovery phrase, archive format
    db/               drift schema and encrypted connection
    design/           design system
    format/           money formatting
    platform/         hardware interfaces and their real implementations
  features/           vault · ledger · insights · receipts · nfc · settings
test/                 unit, widget, router and golden tests (support/ holds fakes)
test_fixtures/        synthetic receipts and one real OCR capture
integration_test/     device tests (encrypted DB, UI flow, recovery, real fingerprint)
android/ · ios/       platform runners; Android signing reads a file outside the repo
docs/                 architecture, ADRs, media, screenshots, release notes
tool/                 showcase, social preview and demo receipt generators
.github/              CI workflow, pull request and issue templates
```

### Stack

| Area | Package / tool | Version |
|---|---|---|
| Framework | Flutter / Dart | 3.50.1 / 3.14 |
| UI | `material_ui` (Material 3), Sora font | 1.12.0 |
| State | `flutter_riverpod` | 3.5.0 |
| Routing | `go_router` | 18.1.5 |
| Database | `drift` + `sqlite3` with SQLite3MultipleCiphers (`chacha20`) | 2.35.4 / 3.9.2 |
| Crypto | `cryptography` (Argon2id, AES-256-GCM) | 2.9.0 |
| Biometrics | `local_auth` | 3.0.2 |
| Key storage | `flutter_secure_storage` (Keystore / Keychain) | 11.2.0 |
| OCR | `google_mlkit_text_recognition` (Latin, on-device) | 1.0.3 |
| Document scanner | `google_mlkit_document_scanner` (Android) | 0.7.2 |
| NFC | `nfc_manager` (NDEF only) | 4.4.0 |
| Charts | `fl_chart` + custom painters | 1.3.2 |
| Android | minSdk 28 (Android 9), targetSdk 36, AGP 9.3, Gradle 9.5, JDK 25 | |

Resolved versions from `pubspec.lock`; full list with licences in [NOTICE.md](NOTICE.md).

### Key decisions

- **Whole-file encryption, not per-field.** SQLite3MultipleCiphers encrypts every page, including indexes, so a copied file reveals nothing.
- **One data key, two wrappers.** A random 256-bit DEK is stored once behind the Keystore (biometric) and once wrapped by the recovery phrase. A new fingerprint invalidates the first copy, never the data.
- **Rule-based receipt parser.** Predictable, testable and offline. It handles ML Kit's column-split output (labels and amounts on separate lines) by cross-checking cash − change, line sums and base + tax.
- **Every hardware dependency behind an interface with a fake,** so the whole app runs and is tested on a laptop, and a demo build simulates biometrics for screenshots.
- **Unlock guard in the router.** Deep links from NFC tags wait for the vault to open, and each tag read is single-use.

### Architecture & engineering practices

- **[Architecture overview](docs/architecture.md):** layers (presentation, domain, data), unidirectional data flow, dependency injection with Riverpod, repository pattern, error handling and the testing pyramid, with diagrams.
- **Architecture Decision Records ([index](docs/adr/README.md)):**
  [0001 Local-first, no network](docs/adr/0001-local-first-no-network.md) ·
  [0002 Whole-database encryption](docs/adr/0002-whole-database-encryption-sqlite3mc.md) ·
  [0003 Hardware-backed key and recovery phrase](docs/adr/0003-hardware-backed-key-with-biometrics-and-recovery-phrase.md) ·
  [0004 On-device OCR](docs/adr/0004-on-device-ocr-with-rule-based-parser.md) ·
  [0005 Riverpod for state and DI](docs/adr/0005-riverpod-for-state-and-dependency-injection.md) ·
  [0006 Hardware behind interfaces](docs/adr/0006-hardware-behind-interfaces-with-fakes.md)
- **Practices:** Gitflow with pull requests and protected `main` and `staging`, Conventional Commits, CI on every pull request, [Keep a Changelog](CHANGELOG.md) with SemVer, [contributing guide](CONTRIBUTING.md) and [security policy](SECURITY.md).

### Security & privacy

A random 256-bit key (DEK) encrypts the whole SQLite file. One copy lives in Android Keystore / iOS Keychain and is released only after user authentication on every read (Android 9+). A second copy is wrapped with a 16-word recovery phrase (Argon2id m=19 MiB t=2, AES-256-GCM); the phrase is never stored. Android backups are excluded, `FLAG_SECURE` blocks screenshots, and the release manifest requests no `INTERNET` permission (ML Kit's telemetry permission is stripped). An internal security review found 14 issues; the medium ones are fixed and covered by tests.

| Threat | Defence |
|---|---|
| Lost or stolen phone | Encrypted database; key behind user authentication |
| Unlocked phone in other hands | Auto-lock when backgrounded; screenshots blocked by default (a setting allows them until the app restarts) |
| Copied database file | Unreadable without the DEK; system backups excluded |
| Cloud, AI or analytics leaks | No network permission; OCR on the device |
| Receipt photo metadata | EXIF removed; photo kept only if the user asks, encrypted |
| Cloned NFC tag | Tag holds only a random UUID; unknown or revoked tags ignored |

**Known limitations:** the DEK is not rotated after an import. Dart strings cannot be wiped, so the hex key handed to SQLite stays in memory while the vault is open. Parser accuracy was measured on synthetic receipts plus one real ML Kit capture, so real-world accuracy is still unmeasured.

## 8. Quality

| Check | Result |
|---|---|
| `flutter analyze` | No issues (2026-12-04) |
| Unit, widget, router and golden tests | 251 passing with `flutter test`, 32 of them golden (2026-12-04) |
| CI on Ubuntu (goldens excluded) | `flutter analyze`, 219 tests and a release APK build on every push and pull request |
| Accessibility | Tap targets, labels and text contrast (Flutter guidelines) on 9 screens in both themes; no overflow at 200 % text (`test/a11y/accessibility_test.dart`) |
| Contrast | WCAG 2.x AA for text in the light and dark palettes (`test/core/design/contrast_test.dart`) |
| Integration tests on an Android 17 (API 37) x86_64 emulator | 4 / 4 passing (2026-12-03) |

- **Unit:** crypto (KDF bounds, key wrapping, tampering), encrypted database (unreadable by plain SQLite, wrong key, rekey), vault lifecycle (invalidated key, lock-during-unlock race), ledger and budgets, receipt parser over 20 synthetic receipts plus a real ML Kit capture, EXIF stripping, NDEF codec, `.cofre` archive (wrong password, tampered data, hostile KDF parameters), CSV formula-injection guard.
- **Widget and golden:** every screen; goldens in light and dark at 360×690 and 430×932. Goldens are rendered on Windows, so CI skips them (`--exclude-tags golden`).
- **Integration (device):** encrypted database on the device (`chacha20`) unreadable by plain SQLite; add an expense through the UI; create → lock → unlock → invalidated key → recovery; **real Keystore and real fingerprint** (the host touches the emulator's sensor with `adb emu finger touch 1`; round trip 1.1 s in a debug build). How to run: [`integration_test/README.md`](integration_test/README.md).
- **Bugs these runs caught, now fixed:** a duplicate `GlobalKey` in the navigation shell after lock and unlock; R8 stripping ML Kit classes in release builds (OCR crashed only in release); the parser picking the cash amount instead of the total on real column-split OCR output.

### Results

Every number states where it comes from. Nothing here was measured on a real phone yet.

| Measure | Result | Source |
|---|---|---|
| Receipt parser on synthetic text | 20 / 20 total, 20 / 20 date, 20 / 20 merchant | `test/features/receipts/receipt_parser_test.dart`, synthetic receipts written with the parser |
| Receipt parser on real ML Kit output | 1 / 1 (total 42.90, date, merchant) | ML Kit on an emulator reading the bundled demo photo; no paper receipt tested yet |
| Receipt OCR, camera to review | 2–4 s | x86_64 emulator, release build, demo receipt |
| Unlock with a real fingerprint | 1.1 s round trip | x86_64 emulator, debug build, `integration_test/biometric_test.dart` |
| APK size | 39.1 MB arm64-v8a · 33.4 MB armeabi-v7a · 41.1 MB x86_64 | `flutter build apk --release --split-per-abi`, 2026-12-04 |
| Network traffic | None possible | No `INTERNET` permission in the merged release manifest |

Reproduce: `flutter test test/features/receipts`, `flutter test integration_test` (see its README), and *Ajustes → Diagnóstico* in the app for latencies.

## 9. Try it

**Minimum requirements:** Android 9 (API 28) or newer with a screen lock and an enrolled fingerprint or face. The Keystore key requires biometrics on every read, so a PIN alone is not enough on Android. Most phones from recent years need the `arm64-v8a` APK. iOS is not built yet.

1. On the phone, tap **Download APK (arm64)** above or scan the QR code: it downloads [`cofre-arm64-v8a.apk`](https://github.com/danielyatacoblas/cofre/releases/latest/download/cofre-arm64-v8a.apk) from the latest release.
2. For old 32-bit phones use [`cofre-armeabi-v7a.apk`](https://github.com/danielyatacoblas/cofre/releases/latest/download/cofre-armeabi-v7a.apk); for emulators, [`cofre-x86_64.apk`](https://github.com/danielyatacoblas/cofre/releases/latest/download/cofre-x86_64.apk).
3. Optional: check the file against `SHA256SUMS.txt` from the release (`sha256sum -c SHA256SUMS.txt --ignore-missing` on a computer).
4. Open the APK. Android asks you to allow your browser or file manager to *install unknown apps*. Allow it for this install, then turn it off again.
5. **Google Play Protect** may warn that the app is unknown because it is not on Google Play. It may offer to scan the app before installing. Only accept for APKs downloaded from this repository's releases.
6. Open Cofre, read the three slides, write the 16-word recovery phrase on paper and confirm three of its words.

Since September 30, 2026, certified Android devices in Brazil, Indonesia, Singapore and Thailand only install apps from verified developers, and Google plans to expand this globally in 2027 ([Android developer verification](https://developer.android.com/developer-verification), consulted 2026-12-04). Installing this APK there may need the developer registration listed in the next section.

### Build from source

Requirements: Flutter 3.50+ (Dart 3.14), Android SDK 36, JDK 25 (Android Studio's bundled runtime works; JDK 17 makes Android Lint crash in release builds).

```bash
flutter pub get
dart run build_runner build            # drift code generation
flutter test                           # unit, widget and golden tests
flutter build apk --release --split-per-abi
```

Release signing reads a properties file kept outside the repository (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`). Its path comes from the `COFRE_SIGNING_PROPERTIES` environment variable, the `cofreSigningProperties` Gradle property in `~/.gradle/gradle.properties`, or `~/.keystores/portafolio.properties`. Without it, release builds are signed with the debug key.

**Demo mode** (for screenshots and videos): fresh vault with fictional data, simulated biometrics, screenshots allowed and a bundled receipt instead of the camera. Never ship it.

```bash
flutter run --release --dart-define=COFRE_DEMO=true
```

## 10. Road to Google Play & App Store

Every fact below was read on the official page linked, on **2026-12-04**. Anything not confirmed there is marked **[unverified]**.

### Google Play

- [ ] **Play Console account:** US$25 one-time registration fee. Personal accounts must verify their identity and their access to an Android device through the Play Console app. ([source](https://support.google.com/googleplay/android-developer/answer/6112435))
- [ ] **Developer verification:** Google Play registers most apps automatically; the rest are registered in Play Console. Enforcement on certified devices began on 2026-09-30 in four countries and expands globally in 2027. ([source](https://developer.android.com/developer-verification))
- [ ] **Data safety form:** required for every app on Google Play, even one that collects no data, plus a privacy policy link. Data processed only on the device does not count as "collected". ([source](https://support.google.com/googleplay/android-developer/answer/10787469))
- [ ] **Financial features declaration:** every app must submit it, including apps that answer "My app doesn't provide any financial features". Whether a personal expense tracker fits one of its categories is **[unverified]**. ([source](https://support.google.com/googleplay/android-developer/answer/13849271))
- [x] **Target API:** since 2026-08-31, new apps and updates must target Android 16 (API 36) or higher. Cofre targets API 36. ([source](https://developer.android.com/google/play/requirements/target-sdk))
- [ ] **Signed Android App Bundle (AAB):** required for new apps since August 2021. Build it with `flutter build appbundle` and the release key. ([source](https://developer.android.com/guide/app-bundle))
- [ ] **Closed test:** personal accounts created after 2023-11-13 must run a closed test with at least 12 testers opted in for 14 consecutive days, then apply for production. Review usually takes seven days or less. ([source](https://support.google.com/googleplay/android-developer/answer/14151465))
- [ ] **Store listing:** icon, feature graphic, screenshots and a hosted privacy policy. Exact asset sizes: **[unverified]**.

### App Store

- [ ] **Apple Developer Program:** US$99 per year, for individuals or organizations. ([source](https://developer.apple.com/programs/))
- [ ] **Mac and Xcode:** since 2026-04-28, uploads must be built with Xcode 26 or later and the iOS 26 SDK; since 2026-09-09, apps must support iOS 13 or later as the minimum target. ([source](https://developer.apple.com/news/upcoming-requirements/)) Xcode is distributed through the Mac App Store, so a Mac is needed in practice; an explicit "macOS only" statement is **[unverified]**. ([source](https://developer.apple.com/xcode/))
- [ ] **App privacy details (privacy labels):** required to submit new apps and updates, with a privacy policy URL. Data processed only on the device does not need to be disclosed. ([source](https://developer.apple.com/app-store/app-privacy-details/))
- [ ] **Guideline 3.2.1:** apps for financial trading, investing or money management should be submitted by the financial institution performing those services. Guideline 5.1.1(ix) asks for a legal entity in regulated fields such as banking and financial services. Whether a personal budgeting app that moves no money falls under these rules is **[unverified]**: confirm with App Review before enrolling as an individual. ([source](https://developer.apple.com/app-store/review/guidelines/))
- [ ] **TestFlight:** up to 100 internal and 10,000 external testers; the first build for external testers needs TestFlight App Review. Build validity period: **[unverified]**. ([source](https://developer.apple.com/testflight/))
- [ ] **iOS build of Cofre:** not built or tested yet. NFC tag reading needs the NFC capability, which requires a paid account.

## 11. Roadmap

**Shipped**
- [x] 0.1.0: encrypted vault, biometric unlock, ledger and budgets, receipt OCR, NFC tags, encrypted backups
- [x] 0.2.0: light, dark and system themes with AA contrast
- [x] 0.3.0: accessibility, haptics, empty and error states, app icon

**v0.4 (next)**
- [ ] Real-phone metrics (unlock, OCR, NFC) published in this README
- [ ] A set of real, anonymised receipts to measure parser accuracy
- [ ] English UI (the app is in Spanish today)
- [ ] Recurring expenses and multi-currency
- [ ] DEK rotation after importing a backup

**v1.0**
- [ ] Google Play release (checklist above) and an iOS build
- [ ] On-device category suggestions (`flutter_litert`)
- [ ] Home-screen widget and a privacy mode when the phone is flipped
- [ ] Optional end-to-end encrypted sync between the user's own devices

### Branching strategy (Gitflow)

| Branch | Purpose | Merges into |
|---|---|---|
| `main` | Released code; every release is tagged. Protected: pull request and green CI required. | - |
| `staging` | Release candidate, checked on an emulator against a QA checklist. Protected like `main`. | `main` |
| `develop` | Integration of finished work for the next release. | `staging` |
| `feature/*` | One feature, e.g. `feature/receipt-ocr`. | `develop` |
| `test/*`, `chore/*`, `docs/*` | Tests, tooling and CI, documentation. | `develop` |
| `hotfix/*` | Urgent fix to released code; starts from `main`. | `main`, then `staging` and `develop` |

**Flow:** `feature/*` → pull request into `develop` → pull request `develop → staging` (QA on the emulator) → pull request `staging → main` → version tag on `main`. Every step is a GitHub pull request merged with a merge commit, and CI runs on all of them.

**Hotfix policy:** a `hotfix/*` branch starts from `main`, enters `main` through a pull request, and is merged back into `staging` and `develop` so the fix is never lost in the next release.

Real history of v0.1.0 to v0.3.0:

```mermaid
gitGraph
   commit id: "Scaffold Flutter project"
   branch staging
   checkout main
   branch develop
   branch feature/design-system
   commit id: "Design system, Sora font"
   checkout develop
   merge feature/design-system
   branch feature/encrypted-vault
   commit id: "Encrypted database, recovery phrase"
   checkout develop
   merge feature/encrypted-vault
   branch feature/biometric-unlock
   commit id: "Biometric unlock"
   checkout develop
   merge feature/biometric-unlock
   branch feature/ledger
   commit id: "Accounts and transactions"
   checkout develop
   merge feature/ledger
   branch feature/analytics
   commit id: "Home insights and budgets"
   checkout develop
   merge feature/analytics
   branch feature/receipt-ocr
   commit id: "On-device receipt OCR"
   checkout develop
   merge feature/receipt-ocr
   branch feature/nfc-quick-add
   commit id: "NFC tags"
   checkout develop
   merge feature/nfc-quick-add
   branch feature/backup-diagnostics
   commit id: "Backups and diagnostics"
   checkout develop
   merge feature/backup-diagnostics
   branch feature/app-shell
   commit id: "Router and deep links"
   checkout develop
   merge feature/app-shell
   branch feature/onboarding-demo-mode
   commit id: "Onboarding and demo mode"
   checkout develop
   merge feature/onboarding-demo-mode
   branch test/integration
   commit id: "Device integration tests"
   checkout develop
   merge test/integration
   branch chore/ci
   commit id: "GitHub Actions CI"
   checkout develop
   merge chore/ci
   branch docs/readme
   commit id: "README, media, gitflow"
   checkout develop
   merge docs/readme
   branch docs/contributing
   commit id: "CONTRIBUTING, templates"
   checkout develop
   merge docs/contributing
   branch chore/release-0.1.0
   commit id: "Changelog 0.1.0"
   checkout develop
   merge chore/release-0.1.0
   checkout staging
   merge develop id: "QA on emulator"
   checkout main
   merge staging
   branch hotfix/ci-jdk
   commit id: "CI on JDK 25"
   checkout main
   merge hotfix/ci-jdk
   checkout staging
   merge hotfix/ci-jdk
   checkout develop
   merge hotfix/ci-jdk
   branch docs/readme-standard
   commit id: "README standard, SECURITY.md"
   checkout develop
   branch docs/architecture
   commit id: "Architecture doc and ADRs"
   checkout develop
   merge docs/architecture
   merge docs/readme-standard
   checkout staging
   merge develop
   checkout main
   merge staging tag: "v0.1.0"
   checkout develop
   branch feature/theme-tokens
   commit id: "Light and dark palettes"
   branch feature/theme-selector
   commit id: "Theme selector"
   branch test/theme-goldens
   commit id: "Goldens in both themes"
   checkout develop
   merge feature/theme-tokens
   merge feature/theme-selector
   branch docs/authorship
   commit id: "Credit the GitHub handle"
   checkout develop
   merge test/theme-goldens
   merge docs/authorship
   branch docs/themes
   commit id: "Theme screenshots and changelog"
   checkout develop
   merge docs/themes
   checkout staging
   merge develop
   checkout main
   merge staging tag: "v0.2.0"
   checkout test/theme-goldens
   branch feature/accessibility
   commit id: "48 dp, TalkBack, large text"
   branch feature/haptics
   commit id: "Haptic feedback"
   branch feature/empty-states
   commit id: "Empty and error states"
   checkout develop
   merge feature/accessibility
   merge feature/haptics
   merge feature/empty-states
   branch feature/app-icon
   commit id: "App icon"
   checkout develop
   merge feature/app-icon
   branch docs/polish
   commit id: "Demo video, changelog 0.3.0"
   checkout develop
   merge docs/polish
   checkout staging
   merge develop
   checkout main
   merge staging tag: "v0.3.0"
```

### How to contribute

Read [CONTRIBUTING.md](CONTRIBUTING.md) for the full guide. In short:

1. Open an issue (bug or feature template) before a large pull request.
2. Branch from `develop` (`feature/<name>`), use Conventional Commits, and open the pull request against `develop` with the template.
3. Run `flutter analyze` and `flutter test` before pushing; CI runs both.
4. Never add a dependency that needs network access, reads bank cards or is GPL/AGPL.

**Suggested good first issues:**
- Add receipt fixtures from other countries to `test_fixtures/receipts/` with their expected totals.
- Translate the UI strings to English with `intl` ARB files.
- Audit screen-reader labels (`Semantics`) on the home and analytics screens.
- Add a "duplicate last expense" action to the transactions list.
- Explain the confidence marks with a short legend on the receipt review screen.

## 12. License, credits & author

- **License:** MIT, see [LICENSE](LICENSE).
- **Font:** [Sora](https://fonts.google.com/specimen/Sora) by The Sora Project Authors, SIL Open Font License 1.1 ([assets/fonts/OFL.txt](assets/fonts/OFL.txt)).
- **Libraries:** Flutter, Riverpod, go_router, drift, sqlite3 and SQLite3MultipleCiphers, cryptography, local_auth, flutter_secure_storage, Google ML Kit, nfc_manager, fl_chart and others; versions and licences in [NOTICE.md](NOTICE.md).
- **Originals:** illustrations (drawn in code), recovery word list, receipt parser, sample receipts and the QR code (generated locally with the `qr` Dart package). Cashew, Flow and Monekin (GPL/AGPL) were studied for UX ideas only; no code was copied.
- **Author:** [danielyatacoblas](https://github.com/danielyatacoblas)

---

## Resumen en español

**Cofre** es una libreta de gastos privada para Android. Todo vive cifrado en el teléfono y se abre con tu huella o tu rostro; la frase de recuperación es la llave de respaldo. Escaneas un recibo y el gasto se llena solo con OCR en el equipo, o tocas una etiqueta NFC propia y tu café queda registrado. Sin cuenta, sin nube y sin conectar el banco.

- **Problema:** las apps de presupuesto piden tus credenciales bancarias o subir tus datos, y mucho del gasto diario en efectivo nunca llega al banco.
- **Para quién:** personas que cuidan su privacidad, freelancers que pagan de su bolsillo, hogares con mucho gasto en efectivo, y equipos fintech, cooperativas o contadores que buscan un módulo offline-first.
- **Temas:** claro, oscuro o según el sistema (desde 0.2.0), con contraste AA verificado.
- **Pulido (0.3.0):** accesibilidad (áreas de 48 dp, TalkBack, texto al 200 %), vibración háptica y estados vacíos ilustrados.
- **Calidad:** 251 pruebas automáticas, CI en cada push y 4/4 pruebas de integración en emulador, incluida una huella real.
- **Probarlo:** descarga [`cofre-arm64-v8a.apk`](https://github.com/danielyatacoblas/cofre/releases/latest/download/cofre-arm64-v8a.apk) de la última versión (Android 9+ con huella o rostro registrados). Play Protect puede advertir que la app es desconocida.
- **Pendiente:** métricas en teléfono real, build de iOS (requiere Mac) y publicación en Google Play.
