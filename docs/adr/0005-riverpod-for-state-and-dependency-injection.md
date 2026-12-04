# 5. Riverpod for state and dependency injection

- Status: Accepted
- Date: 2026-12-04
- Author: [danielyatacoblas](https://github.com/danielyatacoblas)

## Context

The app needs:

- reactive UI over database queries (month summary, budgets, transaction
  lists) that update after any write;
- a single vault state that gates the router and owns the open database;
- the open `AppDatabase` to disappear everywhere at once when the vault locks;
- a way to swap hardware implementations for fakes in tests and for demo
  versions in a screenshot build
  ([ADR 0006](0006-hardware-behind-interfaces-with-fakes.md));
- little boilerplate, because one developer maintains it.

## Decision

Use `flutter_riverpod` (3.5.0) for both state management and dependency
injection. No other DI container or service locator.

- **Infrastructure as providers.** Each hardware or service dependency is a
  `Provider` returning the real implementation: `keyVaultProvider`,
  `biometricGateProvider`, `textRecognizerProvider`, `receiptCaptureProvider`,
  `nfcTagServiceProvider`, `fileGatewayProvider`, `secureScreenProvider`.
  Services are built from them (`vaultServiceProvider`,
  `receiptServiceProvider`, `backupServiceProvider`).
- **Vault state as a `Notifier`.** `VaultController extends
  Notifier<VaultState>` (`lib/features/vault/presentation/vault_controller.dart`)
  holds `VaultStatus` (`loading`, `absent`, `locked`, `unlocked`,
  `needsRecovery`), the open `AppDatabase` and the last user message. It maps
  typed exceptions to messages, deduplicates concurrent unlocks
  (`_unlocking`) and discards an unlock that finishes after `lock()`
  (`_generation`).
- **Database scoped to the vault.** `databaseProvider` selects
  `VaultState.db` and throws when locked. Repository providers watch it, so a
  lock disposes repositories and their streams.
- **Reads as `StreamProvider`s** over drift `watch` streams
  (`accountsProvider`, `transactionsProvider`, `monthSummaryProvider`,
  `budgetsProvider`, `nfcTemplatesProvider`). Writes are plain repository
  calls from the screen.
- **Router from a provider.** `routerProvider` builds `GoRouter` and refreshes
  it from `VaultStatus` through a small `ChangeNotifier` bridge
  (`_VaultListenable`).
- **Cross-feature hooks as providers.** `onVaultOpenedProvider` is a no-op by
  default; `main.dart` overrides it to seed defaults and record metrics, so
  the vault feature does not import ledger or settings code.
- **Overrides** replace implementations in three places: `main.dart`
  (production hook), `prepareDemo()` in `lib/app/demo.dart` (demo build), and
  tests (`ProviderContainer(overrides:)`, `dbOverrides` in
  `test/support/harness.dart`).

## Alternatives considered

- **Bloc / Cubit.** Explicit events and good tooling. Rejected: more
  boilerplate per feature, and DI would still need `get_it` or
  `RepositoryProvider` alongside it.
- **Provider (package).** Simpler, but tied to the widget tree: services
  cannot be read outside widgets, and overriding nested dependencies in tests
  is clumsier.
- **`get_it` plus `ChangeNotifier`/`ValueNotifier`.** Minimal, but a global
  mutable registry makes test isolation and "dispose everything on lock"
  manual.
- **Code-generated Riverpod (`riverpod_generator`).** Less typing for
  families. Rejected for now: one more build_runner step next to drift's, for
  a provider graph of a few dozen entries.

## Consequences

Positive:

- One mechanism for state and DI; overrides make tests and the demo build
  possible without conditional code in services.
- Locking the vault invalidates the whole data graph through one provider.
- Unit tests can drive `VaultController` with a `ProviderContainer` and no
  widgets (`test/features/vault/vault_controller_test.dart`).

Negative:

- Providers are global top-level declarations; nothing stops a screen outside
  the unlock guard from reading `databaseProvider`. The rule ("only read it
  behind the unlock guard") is a comment, not enforced.
- Providers are declared in presentation files, so a domain service's wiring
  lives in the UI layer (`vaultServiceProvider` in `vault_controller.dart`).
- `ref.read` versus `ref.watch` mistakes compile fine and show up only as
  stale UI or extra rebuilds.
- Riverpod 3 API changes between major versions have to be absorbed by hand.
