# Third-party notices

Cofre is MIT-licensed. It depends on the following packages; their licenses apply to their code.

| Package | Version | License | Copyright |
|---|---|---|---|
| app_links | 7.2.2 | Apache-2.0 | (none in LICENSE file; Apache-2.0 text only) |
| archive | 4.7.1 | MIT | Copyright (c) 2013-2021 Brendan Duncan. |
| crypto | 3.0.8 | BSD-3-Clause | Copyright 2015, the Dart project authors. |
| cryptography | 2.9.0 | Apache-2.0 | (none in LICENSE file; Apache-2.0 text only) |
| drift | 2.35.4 | MIT | Copyright (c) 2021 Simon Binder |
| file_picker | 13.4.1 | MIT | Copyright (c) 2018 Miguel Ruivo |
| fl_chart | 1.3.2 | MIT | Copyright (c) 2022 Flutter 4 Fun |
| flutter_riverpod | 3.5.0 | MIT | Copyright (c) 2020 Remi Rousselet |
| flutter_secure_storage | 11.2.0 | BSD-3-Clause | Copyright 2017 German Saprykin |
| go_router | 18.1.5 | BSD-3-Clause | Copyright 2013 The Flutter Authors |
| google_mlkit_document_scanner | 0.7.2 | MIT (Flutter wrapper) | Copyright (c) 2026 flutter-ml.dev. |
| google_mlkit_text_recognition | 1.0.3 | MIT (Flutter wrapper) | Copyright (c) 2026 flutter-ml.dev. |
| image | 4.13.1 | MIT | Copyright (c) 2013-2022 Brendan Duncan. |
| image_picker | 1.2.4 | BSD-3-Clause | Copyright 2013 The Flutter Authors |
| intl | 0.20.3 | BSD-3-Clause | Copyright 2013, the Dart project authors. |
| local_auth | 3.0.2 | BSD-3-Clause | Copyright 2013 The Flutter Authors |
| material_ui | 1.12.0 | BSD-3-Clause | Copyright 2013 The Flutter Authors |
| nfc_manager | 4.4.0 | MIT | Copyright (c) 2019 okadan |
| path | 1.9.1 | BSD-3-Clause | Copyright 2014, the Dart project authors. |
| path_provider | 2.1.6 | BSD-3-Clause | Copyright 2013 The Flutter Authors |
| share_plus | 13.3.1 | BSD-3-Clause | Copyright 2017, the Flutter project authors. All rights reserved. |
| sqlite3 | 3.9.2 | MIT | Copyright (c) 2020 Simon Binder |
| uuid | 4.6.0 | MIT | Copyright (c) 2021 Yulian Kuncheff |

Versions are the resolved versions in `pubspec.lock`. The Flutter SDK (BSD-3-Clause, Google) is not listed.

## Native binaries

- **SQLite3MultipleCiphers** (built by the `sqlite3` package hook, `source: sqlite3mc`): the `sqlite3` package doc (`doc/hook.md`) states that SQLite3 Multiple Ciphers has its own license, without naming it. SQLite3 itself is public domain. SQLite3MultipleCiphers: MIT according to the upstream repository utelle/SQLite3MultipleCiphers [not verified on this machine].
- **Google ML Kit** (used by `google_mlkit_text_recognition` and `google_mlkit_document_scanner`): the packages' READMEs say only that the Flutter wrapper is MIT and that the plugin is not sponsored or maintained by Google. The ML Kit SDK and models are Google's, with Google's own terms, which the READMEs do not quote. The document scanner README states that its UI flow and ML models are delivered through Google Play services and not bundled in the app. The text recognition README states that on iOS, model resource bundles are downloaded separately. Check Google's ML Kit terms before publishing.

## Copyleft check

No GPL/AGPL/LGPL dependencies found among the runtime dependencies (direct and transitive) in `pubspec.lock`.

One weak copyleft license was found: `dbus` 0.8.1 (transitive, via `file_picker_linux`) is MPL-2.0, which applies per file. Its LICENSE text mentions GNU licenses only as possible secondary licenses under MPL-2.0 section 1.12; this is not a GPL dependency.

Generated: 2026-12-03

## Fonts

| Font | Weights bundled | License | Source |
|---|---|---|---|
| Sora | Regular 400, Medium 500, SemiBold 600, Bold 700 | SIL Open Font License 1.1 (`assets/fonts/OFL.txt`) | fonts.google.com, downloaded 2026-12-03. Copyright 2019 The Sora Project Authors |
