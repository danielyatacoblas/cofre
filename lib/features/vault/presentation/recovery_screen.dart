import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/presentation/appearance_providers.dart';

import '../../../core/crypto/recovery_phrase.dart';
import 'vault_controller.dart';

/// Recovers the vault after the hardware key was invalidated.
class RecoveryScreen extends ConsumerStatefulWidget {
  const RecoveryScreen({super.key});

  @override
  ConsumerState<RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends ConsumerState<RecoveryScreen> {
  final _controller = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final phrase = RecoveryPhrase.tryParse(_controller.text);
    if (phrase == null) {
      setState(
        () => _error =
            'Escribe las ${RecoveryPhrase.wordCount} palabras de tu frase, '
            'separadas por espacios.',
      );
      ref.read(hapticsProvider).error();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await ref.read(vaultControllerProvider.notifier).recover(phrase);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!ok) _error = 'La frase no abre esta bóveda.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(vaultControllerProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recuperar bóveda'),
        leading: state.status == VaultStatus.locked
            ? BackButton(onPressed: () => context.go('/unlock'))
            : null,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (state.message != null &&
              state.status == VaultStatus.needsRecovery)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(state.message!),
            ),
          const Text(
            'Tu frase se usa solo en este teléfono para descifrar la llave de '
            'la bóveda. Luego la llave se vuelve a guardar con tu biometría '
            'actual.',
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('recovery-input'),
            controller: _controller,
            minLines: 3,
            maxLines: 5,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Frase de recuperación',
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _error!,
                key: const Key('recovery-error'),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('recovery-submit'),
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Recuperar'),
          ),
        ],
      ),
    );
  }
}
