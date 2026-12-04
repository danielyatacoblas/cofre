import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/presentation/appearance_providers.dart';

import '../../../core/crypto/key_wrap.dart';
import '../../../core/crypto/recovery_phrase.dart';
import 'phrase_grid.dart';
import 'vault_controller.dart';

/// Replaces the recovery phrase. Needs the current one; the database key
/// does not change.
class ChangePhraseScreen extends ConsumerStatefulWidget {
  const ChangePhraseScreen({super.key, this.phraseFactory});
  final RecoveryPhrase Function()? phraseFactory;

  @override
  ConsumerState<ChangePhraseScreen> createState() => _ChangePhraseScreenState();
}

class _ChangePhraseScreenState extends ConsumerState<ChangePhraseScreen> {
  final _current = TextEditingController();
  RecoveryPhrase? _currentPhrase;
  RecoveryPhrase? _next;
  bool _wrote = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    super.dispose();
  }

  void _checkCurrent() {
    final p = RecoveryPhrase.tryParse(_current.text);
    if (p == null) {
      ref.read(hapticsProvider).error();
      setState(() => _error = 'Escribe las 16 palabras de tu frase actual.');
      return;
    }
    setState(() {
      _error = null;
      _currentPhrase = p;
      _next = (widget.phraseFactory ?? RecoveryPhrase.generate)();
    });
  }

  Future<void> _apply() async {
    setState(() => _busy = true);
    try {
      final service = await ref.read(vaultServiceProvider.future);
      await service.changePhrase(_currentPhrase!, _next!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Frase de recuperación cambiada.')),
      );
      context.pop();
    } on WrongPassphraseException {
      if (!mounted) return;
      ref.read(hapticsProvider).error();
      setState(() {
        _busy = false;
        _next = null;
        _wrote = false;
        _error = 'La frase actual no es correcta.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Cambiar frase de recuperación')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (_next == null) ...[
            TextField(
              key: const Key('change-current'),
              controller: _current,
              minLines: 3,
              maxLines: 5,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(labelText: 'Frase actual'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('change-next'),
              onPressed: _checkCurrent,
              child: const Text('Continuar'),
            ),
          ] else ...[
            const Text('Tu nueva frase. Anótala y guarda la anterior lejos.'),
            const SizedBox(height: 16),
            PhraseGrid(words: _next!.words),
            CheckboxListTile(
              key: const Key('change-wrote'),
              value: _wrote,
              onChanged: (v) => setState(() => _wrote = v ?? false),
              title: const Text('La anoté en un lugar seguro'),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
            FilledButton(
              key: const Key('change-apply'),
              onPressed: _wrote && !_busy ? _apply : null,
              child: const Text('Usar la nueva frase'),
            ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _error!,
                key: const Key('change-error'),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }
}
