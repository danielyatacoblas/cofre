import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/presentation/appearance_providers.dart';

import '../../../core/crypto/recovery_phrase.dart';
import '../../../core/design/design.dart';
import 'phrase_grid.dart';
import 'vault_controller.dart';

/// Creates the vault. The recovery phrase must be written down and three of
/// its words typed back before the vault is created.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.phraseFactory, this.random});

  /// Injectable for tests.
  final RecoveryPhrase Function()? phraseFactory;
  final Random? random;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

enum _Step { intro, phrase, confirm }

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  _Step _step = _Step.intro;
  RecoveryPhrase? _phrase;
  bool _wroteItDown = false;
  late List<int> _checkPositions;
  final _controllers = List.generate(3, (_) => TextEditingController());
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _startPhrase() async {
    if (ref.read(demoOnboardingProvider)) {
      final ctrl = ref.read(vaultControllerProvider.notifier);
      await ctrl.create(RecoveryPhrase.generate());
      await ctrl.lock();
      return;
    }
    final phrase = (widget.phraseFactory ?? RecoveryPhrase.generate)();
    final rng = widget.random ?? Random.secure();
    final positions = List.generate(RecoveryPhrase.wordCount, (i) => i)
      ..shuffle(rng);
    setState(() {
      _phrase = phrase;
      _checkPositions = positions.take(3).toList()..sort();
      _step = _Step.phrase;
    });
  }

  Future<void> _confirm() async {
    final phrase = _phrase!;
    for (var i = 0; i < 3; i++) {
      final typed = RecoveryPhrase.normalize(_controllers[i].text);
      if (typed != phrase.words[_checkPositions[i]]) {
        setState(
          () => _error = 'La palabra #${_checkPositions[i] + 1} no coincide.',
        );
        ref.read(hapticsProvider).error();
        return;
      }
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    await ref.read(vaultControllerProvider.notifier).create(phrase);
    if (!mounted) return;
    final message = ref.read(vaultControllerProvider).message;
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = switch (_step) {
      _Step.intro => _Intro(onNext: _startPhrase),
      _Step.phrase => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'Tu frase de recuperación',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'Es la única forma de recuperar tus datos si cambias de huella o '
            'de teléfono. Anótala en papel. Cofre no la guarda y nadie puede '
            'recuperarla por ti.',
          ),
          const SizedBox(height: 16),
          PhraseGrid(words: _phrase!.words),
          const SizedBox(height: 16),
          CheckboxListTile(
            key: const Key('wrote-it-down'),
            value: _wroteItDown,
            onChanged: (v) => setState(() => _wroteItDown = v ?? false),
            title: const Text('La anoté en un lugar seguro'),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('phrase-next'),
            onPressed: _wroteItDown
                ? () => setState(() => _step = _Step.confirm)
                : null,
            child: const Text('Continuar'),
          ),
        ],
      ),
      _Step.confirm => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Confirma tu frase', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          const Text('Escribe estas palabras de tu frase.'),
          const SizedBox(height: 16),
          for (var i = 0; i < 3; i++) ...[
            TextField(
              key: Key('confirm-$i'),
              controller: _controllers[i],
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'Palabra #${_checkPositions[i] + 1}',
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          FilledButton(
            key: const Key('create-vault'),
            onPressed: _busy ? null : _confirm,
            child: _busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Crear bóveda'),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() => _step = _Step.phrase),
            child: const Text('Ver la frase otra vez'),
          ),
        ],
      ),
    };
    return Scaffold(body: SafeArea(child: body));
  }
}

class _Intro extends StatefulWidget {
  const _Intro({required this.onNext});
  final VoidCallback onNext;

  @override
  State<_Intro> createState() => _IntroState();
}

class _IntroState extends State<_Intro> {
  final _pages = PageController();
  int _page = 0;

  static const _slides = [
    (
      CofreArt.vault,
      'Tu dinero, en tu bóveda',
      'Tus gastos viven solo en este teléfono, cifrados. Se abren con tu '
          'huella o tu rostro.',
    ),
    (
      CofreArt.receipt,
      'Escanea, no tipees',
      'Toma foto a un recibo: el texto se lee en el equipo y el gasto se '
          'llena solo. La foto nunca sale del teléfono.',
    ),
    (
      CofreArt.tag,
      'Un toque y listo',
      'Graba una etiqueta NFC para tu café de cada día y regístralo '
          'acercando el teléfono.',
    ),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final last = _page == _slides.length - 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Cofre',
                  style: text.titleLarge,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(
                Icons.cloud_off_rounded,
                size: 18,
                color: context.palette.textSecondary,
              ),
              const SizedBox(width: 6),
              Text('Sin nube', style: text.labelMedium),
            ],
          ),
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                for (final (art, title, body) in _slides)
                  LayoutBuilder(
                    builder: (context, c) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: c.maxHeight),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Center(
                              child: CofreIllustration(
                                art,
                                size: (c.maxWidth * 0.8).clamp(160, 300),
                              ),
                            ),
                            const SizedBox(height: CofreSpace.xl),
                            Text(title, style: text.displaySmall),
                            const SizedBox(height: CofreSpace.sm),
                            Text(
                              body,
                              style: text.bodyLarge?.copyWith(
                                color: context.palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: CofreSpace.md),
          Row(
            children: [
              Semantics(
                label: 'Página ${_page + 1} de ${_slides.length}',
                excludeSemantics: true,
                child: Row(
                  children: [
                    for (var i = 0; i < _slides.length; i++)
                      AnimatedContainer(
                        duration: CofreMotion.fast,
                        margin: const EdgeInsets.only(right: 6),
                        width: i == _page ? 22 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _page
                              ? context.palette.accentInk
                              : context.palette.outline,
                          borderRadius: BorderRadius.circular(CofreRadius.pill),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: last
                      ? null
                      : TextButton(
                          key: const Key('onboarding-next'),
                          onPressed: () => _pages.nextPage(
                            duration: CofreMotion.medium,
                            curve: CofreMotion.curve,
                          ),
                          child: const Text(
                            'Siguiente',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: CofreSpace.md),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('onboarding-start'),
              onPressed: widget.onNext,
              child: const Text('Crear mi bóveda'),
            ),
          ),
        ],
      ),
    );
  }
}
