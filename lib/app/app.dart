import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design/tokens.dart';
import '../core/platform/lock_guard.dart';
import '../features/settings/presentation/appearance_providers.dart';
import 'deep_links.dart';
import 'localizations.dart';
import '../features/vault/presentation/vault_controller.dart';
import 'router.dart';
import 'theme.dart';

class CofreApp extends ConsumerStatefulWidget {
  const CofreApp({super.key, this.enableDeepLinks = true});

  /// Off in tests (no platform channel for app_links).
  final bool enableDeepLinks;

  @override
  ConsumerState<CofreApp> createState() => _CofreAppState();
}

class _CofreAppState extends ConsumerState<CofreApp> {
  late final AppLifecycleListener _lifecycle;
  DeepLinks? _links;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: _lockIfAway,
      onPause: _lockIfAway,
    );
    if (widget.enableDeepLinks) {
      _links = DeepLinks(ref.read(routerProvider))..start();
    }
  }

  void _lockIfAway() {
    if (LockGuard.externalActivityInProgress) return;
    ref.read(vaultControllerProvider.notifier).lock();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _links?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Cofre',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [CofreMaterialLocalizations.delegate],
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      themeAnimationDuration: CofreMotion.medium,
      themeAnimationCurve: CofreMotion.curve,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
