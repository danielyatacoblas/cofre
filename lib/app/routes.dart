import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design/tokens.dart';

import '../features/insights/presentation/home_screen.dart';
import '../features/ledger/presentation/budgets_screen.dart';
import '../features/ledger/presentation/transactions_screen.dart';
import '../features/ledger/presentation/tx_form_screen.dart';
import '../features/receipts/domain/receipt_service.dart';
import '../features/receipts/presentation/review_screen.dart';
import '../features/receipts/presentation/scan_screen.dart';
import '../features/nfc/presentation/nfc_screen.dart';
import '../features/nfc/presentation/nfc_tap_screen.dart';
import '../features/nfc/presentation/nfc_template_form.dart';
import '../features/settings/presentation/backup_screen.dart';
import '../features/settings/presentation/diagnostics_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/vault/presentation/change_phrase_screen.dart';

/// Pushed screens slide up and fade in.
GoRoute _route(String path, Widget Function(GoRouterState) build) => GoRoute(
  path: path,
  pageBuilder: (_, state) => CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: CofreMotion.medium,
    reverseTransitionDuration: CofreMotion.fast,
    child: build(state),
    transitionsBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: CofreMotion.curve,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.06),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  ),
);

/// Routes behind the unlock guard.
final List<RouteBase> appRoutes = [
  StatefulShellRoute.indexedStack(
    // No transition: when the vault locks and unlocks, the old shell page
    // must be gone before the new one mounts, or the shell's GlobalKey
    // would appear twice in the tree.
    pageBuilder: (context, state, shell) =>
        NoTransitionPage<void>(child: _HomeShell(shell: shell)),
    branches: [
      StatefulShellBranch(
        routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(path: '/tx', builder: (_, _) => const TransactionsScreen()),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(path: '/budgets', builder: (_, _) => const BudgetsScreen()),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
        ],
      ),
    ],
  ),
  _route('/tx/new', (s) => TxFormScreen(draft: s.extra as TxDraft?)),
  _route('/scan', (_) => const ScanScreen()),
  _route('/nfc', (_) => const NfcScreen()),
  _route('/nfc/new', (_) => const NfcTemplateFormScreen()),
  _route(
    '/gasto',
    (s) => NfcTapScreen(
      tagUuid: s.uri.queryParameters['t'],
      nonce: s.uri.queryParameters['n'],
    ),
  ),
  _route('/backup', (_) => const BackupScreen()),
  _route('/phrase', (_) => const ChangePhraseScreen()),
  _route('/diagnostics', (_) => const DiagnosticsScreen()),
  _route(
    '/scan/review',
    (s) => ReceiptReviewScreen(scan: s.extra! as ReceiptScan),
  ),
  _route(
    '/tx/:id',
    (s) => TxFormScreen(txId: int.parse(s.pathParameters['id']!)),
  ),
];

class _HomeShell extends StatelessWidget {
  const _HomeShell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: shell,
    bottomNavigationBar: NavigationBar(
      selectedIndex: shell.currentIndex,
      onDestinationSelected: (i) =>
          shell.goBranch(i, initialLocation: i == shell.currentIndex),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: 'Inicio',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long),
          label: 'Movimientos',
        ),
        NavigationDestination(
          icon: Icon(Icons.donut_large_outlined),
          selectedIcon: Icon(Icons.donut_large),
          label: 'Analítica',
        ),
        NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          selectedIcon: Icon(Icons.settings),
          label: 'Ajustes',
        ),
      ],
    ),
  );
}
