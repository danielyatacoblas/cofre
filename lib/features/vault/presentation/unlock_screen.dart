import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/domain/diagnostics.dart';
import '../../../core/design/design.dart';
import 'vault_controller.dart';

class UnlockScreen extends ConsumerStatefulWidget {
  const UnlockScreen({super.key, this.autoPrompt = true});

  /// Show the system prompt as soon as the screen opens.
  final bool autoPrompt;

  @override
  ConsumerState<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends ConsumerState<UnlockScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ColdStart.markUnlockFrame(),
    );
    if (widget.autoPrompt) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
    }
  }

  Future<void> _unlock() async {
    if (_busy) return;
    setState(() => _busy = true);
    await ref.read(vaultControllerProvider.notifier).unlock();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final message = ref.watch(vaultControllerProvider.select((s) => s.message));
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight - 40),
              child: Column(
                children: [
                  Row(
                    children: [
                      Text('Cofre', style: text.titleLarge),
                      const Spacer(),
                      Icon(
                        Icons.verified_user_outlined,
                        size: 18,
                        color: context.palette.positive,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Cifrado en el equipo',
                          style: text.labelMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: CofreSpace.xl),
                  CofreIllustration(
                    CofreArt.vault,
                    size: (c.maxWidth * 0.62).clamp(140, 260),
                  ),
                  const SizedBox(height: CofreSpace.lg),
                  Text(
                    'Cofre está bloqueado',
                    style: text.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: CofreSpace.xs),
                  Text(
                    'Confirma que eres tú para abrir tu bóveda.',
                    style: text.bodyMedium?.copyWith(
                      color: context.palette.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (message != null) ...[
                    const SizedBox(height: CofreSpace.sm),
                    Text(
                      message,
                      key: const Key('unlock-message'),
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(
                        color: context.palette.negative,
                      ),
                    ),
                  ],
                  const SizedBox(height: CofreSpace.xl),
                  _FingerprintButton(busy: _busy, onTap: _unlock),
                  const SizedBox(height: CofreSpace.lg),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('unlock-button'),
                      onPressed: _busy ? null : _unlock,
                      child: const Text('Desbloquear'),
                    ),
                  ),
                  const SizedBox(height: CofreSpace.xs),
                  TextButton(
                    key: const Key('go-recover'),
                    onPressed: () => context.go('/recover'),
                    child: const Text('Usar frase de recuperación'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Big round fingerprint target with a slow pulse.
class _FingerprintButton extends StatefulWidget {
  const _FingerprintButton({required this.busy, required this.onTap});
  final bool busy;
  final VoidCallback onTap;

  @override
  State<_FingerprintButton> createState() => _FingerprintButtonState();
}

class _FingerprintButtonState extends State<_FingerprintButton>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void initState() {
    super.initState();
    // No endless animation under tests (pumpAndSettle would never settle).
    if (Platform.environment['FLUTTER_TEST'] != 'true') _pulse.repeat();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Desbloquear con huella',
    child: GestureDetector(
      onTap: widget.busy ? null : widget.onTap,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (_, child) => Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: context.palette.surface,
            boxShadow: [
              BoxShadow(
                color: context.palette.accentInk.withValues(
                  alpha: 0.25 * (1 - _pulse.value),
                ),
                blurRadius: 4,
                spreadRadius: 18 * _pulse.value,
              ),
            ],
          ),
          child: child,
        ),
        child: Icon(
          Icons.fingerprint_rounded,
          size: 48,
          color: context.palette.accentInk,
        ),
      ),
    ),
  );
}
