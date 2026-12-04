import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/vault/presentation/onboarding_screen.dart';
import '../features/vault/presentation/recovery_screen.dart';
import '../features/vault/presentation/unlock_screen.dart';
import '../features/vault/presentation/vault_controller.dart';
import 'demo.dart' show kDemoMode;
import 'routes.dart';

const _authRoutes = {'/loading', '/onboarding', '/unlock', '/recover'};

/// Routes built from `state.extra`, which is lost across a redirect.
const _extraRoutes = {'/scan/review'};

/// Where to return after unlocking: the requested location, or the one
/// remembered by `/loading?from=...` during a cold start.
String? _pendingFrom(GoRouterState state, bool onAuth) {
  if (onAuth) return state.uri.queryParameters['from'];
  if (_extraRoutes.contains(state.matchedLocation)) return null;
  return state.uri.toString();
}

String _withFrom(String path, String? from) => from == null
    ? path
    : Uri(path: path, queryParameters: {'from': from}).toString();

/// Bridges vault status changes to go_router's refresh.
class _VaultListenable extends ChangeNotifier {
  _VaultListenable(Ref ref) {
    ref.listen(
      vaultControllerProvider.select((s) => s.status),
      (_, _) => notifyListeners(),
    );
  }
}

GoRoute _instant(String path, Widget child) => GoRoute(
  path: path,
  pageBuilder: (_, state) =>
      NoTransitionPage<void>(key: state.pageKey, child: child),
);

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _VaultListenable(ref);
  ref.onDispose(refresh.dispose);
  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final status = ref.read(vaultControllerProvider).status;
      final loc = state.matchedLocation;
      final onAuth = _authRoutes.contains(loc);
      switch (status) {
        case VaultStatus.loading:
          // A tag read can arrive before the vault status is known.
          return loc == '/loading'
              ? null
              : _withFrom('/loading', _pendingFrom(state, onAuth));
        case VaultStatus.absent:
          return loc == '/onboarding' ? null : '/onboarding';
        case VaultStatus.needsRecovery:
          return loc == '/recover' ? null : '/recover';
        case VaultStatus.locked:
          if (loc == '/unlock' || loc == '/recover') return null;
          // Remember where the user was going (e.g. an NFC deep link).
          return _withFrom('/unlock', _pendingFrom(state, onAuth));
        case VaultStatus.unlocked:
          if (!onAuth) return null;
          final from = state.uri.queryParameters['from'];
          return from ?? '/';
      }
    },
    routes: [
      // Vault routes swap the whole stack: no transitions (see routes.dart).
      _instant(
        '/loading',
        const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      _instant('/onboarding', const OnboardingScreen()),
      // The demo build waits for a tap so the lock screen can be captured.
      _instant('/unlock', const UnlockScreen(autoPrompt: !kDemoMode)),
      _instant('/recover', const RecoveryScreen()),
      ...appRoutes,
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
