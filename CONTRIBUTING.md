# Contributing to Cofre

Thanks for helping. Cofre is a local-first, privacy-first app: every change must keep user data on the device.

## Branching strategy (Gitflow)

| Branch | Purpose | Merges into |
|---|---|---|
| `main` | Released code. Every release is tagged (`v0.1.0`). Protected. | - |
| `staging` | Release candidate, tested on an emulator or device before it reaches `main`. Protected. | `main` |
| `develop` | Integration branch for the next release. | `staging` |
| `feature/*` | One feature (`feature/receipt-ocr`). | `develop` |
| `test/*`, `chore/*`, `docs/*` | Tests, tooling or CI, documentation. | `develop` |
| `hotfix/*` | Urgent fix to released code. Starts from `main`. | `main`, then `staging` and `develop` |

1. Branch from `develop`: `git switch -c feature/<short-name> develop`.
2. Commit with Conventional Commits and open a pull request against `develop`.
3. When `develop` is ready, a pull request `develop → staging` runs the QA checklist.
4. A pull request `staging → main` ships the release, and `main` gets the version tag.
5. A hotfix starts from `main`, merges into `main` by pull request, and is merged back into `staging` and `develop`.

Pull requests are merged with a merge commit (no squash), so each branch stays visible in the history.

## Commit messages

Use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/):

```
feat(receipts): read totals split across OCR columns
fix(vault): stay locked when the app goes to the background while opening
docs: explain release signing
```

Types: `feat`, `fix`, `test`, `docs`, `refactor`, `perf`, `chore`, `ci`. Write the subject in the imperative, under 72 characters.

## Before opening a pull request

```bash
dart run build_runner build   # if you changed tables or drift queries
flutter analyze
flutter test
```

CI runs `flutter analyze`, the tests without goldens and a release APK build on every pull request. Goldens are rendered on Windows; regenerate them there with `flutter test --update-goldens test/goldens`.

## Rules

- No network access: do not add the `INTERNET` permission or a package that needs it.
- Never read bank cards over NFC; only Cofre's own NDEF tags.
- No GPL or AGPL dependencies, and no code copied from copyleft apps.
- Never commit signing keys, `.properties` files with passwords, `.env` files or real user data.
- Fictional data only in tests, fixtures and screenshots.

## Reporting security issues

Do not open a public issue for a vulnerability. Contact the maintainer through the GitHub profile [@danielyatacoblas](https://github.com/danielyatacoblas) first.
