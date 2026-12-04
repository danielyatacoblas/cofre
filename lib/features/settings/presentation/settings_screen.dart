import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/platform/secure_screen.dart';
import '../../ledger/data/seed.dart';
import '../../vault/presentation/vault_controller.dart';
import 'appearance_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _loadDemo(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cargar datos de demo'),
        content: const Text(
          'Agrega movimientos ficticios de este mes y el anterior. Útil para '
          'probar la app o grabar el video del portafolio.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('demo-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cargar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await seedDemoData(ref.read(databaseProvider));
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Datos de demo cargados.')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        children: [
          const _Header('Seguridad'),
          ListTile(
            key: const Key('settings-lock'),
            leading: const Icon(Icons.lock_outline),
            title: const Text('Bloquear ahora'),
            onTap: () => ref.read(vaultControllerProvider.notifier).lock(),
          ),
          ListTile(
            key: const Key('settings-phrase'),
            leading: const Icon(Icons.key_outlined),
            title: const Text('Cambiar frase de recuperación'),
            onTap: () => context.push('/phrase'),
          ),
          const _ScreenshotsTile(),
          ListTile(
            key: const Key('settings-diagnostics'),
            leading: const Icon(Icons.speed_outlined),
            title: const Text('Diagnóstico'),
            subtitle: const Text('Hardware detectado y métricas medidas'),
            onTap: () => context.push('/diagnostics'),
          ),
          const _Header('Datos'),
          ListTile(
            key: const Key('settings-backup'),
            leading: const Icon(Icons.save_alt),
            title: const Text('Respaldo y exportación'),
            subtitle: const Text('.cofre cifrado o CSV'),
            onTap: () => context.push('/backup'),
          ),
          ListTile(
            key: const Key('settings-demo'),
            leading: const Icon(Icons.auto_awesome_outlined),
            title: const Text('Cargar datos de demo'),
            subtitle: const Text('Comercios y montos ficticios'),
            onTap: () => _loadDemo(context, ref),
          ),
          const _Header('Apariencia'),
          const _ThemeModeSelector(),
          SwitchListTile(
            key: const Key('settings-haptics'),
            secondary: const Icon(Icons.vibration_rounded),
            title: const Text('Vibración'),
            subtitle: const Text('Al guardar, desbloquear y en errores'),
            value: ref.watch(hapticsEnabledProvider),
            onChanged: (v) => ref.read(hapticsEnabledProvider.notifier).set(v),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

/// System, light or dark. Saved outside the vault so it applies on the
/// lock screen too.
class _ThemeModeSelector extends ConsumerWidget {
  const _ThemeModeSelector();

  static const _options = [
    (ThemeMode.system, 'Sistema', Icons.brightness_auto_outlined),
    (ThemeMode.light, 'Claro', Icons.light_mode_outlined),
    (ThemeMode.dark, 'Oscuro', Icons.dark_mode_outlined),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: SegmentedButton<ThemeMode>(
        key: const Key('settings-theme'),
        showSelectedIcon: false,
        expandedInsets: EdgeInsets.zero,
        segments: [
          for (final (value, label, icon) in _options)
            ButtonSegment(
              value: value,
              icon: Icon(icon, size: 18),
              label: Text(label, key: Key('theme-${value.name}')),
            ),
        ],
        selected: {mode},
        onSelectionChanged: (s) {
          ref.read(hapticsProvider).selection();
          ref.read(themeModeProvider.notifier).set(s.single);
        },
      ),
    );
  }
}

final secureScreenProvider = Provider<SecureScreen>(
  (ref) => MethodChannelSecureScreen(),
);

/// Screenshots are blocked by default (FLAG_SECURE). Allowing them lasts
/// until the app restarts, e.g. to record the portfolio video.
class _ScreenshotsTile extends ConsumerStatefulWidget {
  const _ScreenshotsTile();

  @override
  ConsumerState<_ScreenshotsTile> createState() => _ScreenshotsTileState();
}

class _ScreenshotsTileState extends ConsumerState<_ScreenshotsTile> {
  static bool _allowed = false;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    key: const Key('settings-screenshots'),
    secondary: const Icon(Icons.screenshot_monitor_outlined),
    title: const Text('Permitir capturas de pantalla'),
    subtitle: const Text('Se vuelve a bloquear al reiniciar la app'),
    value: _allowed,
    onChanged: (v) async {
      await ref.read(secureScreenProvider).setSecure(!v);
      setState(() => _allowed = v);
    },
  );
}
