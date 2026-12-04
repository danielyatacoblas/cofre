import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/presentation/appearance_providers.dart';

import '../data/nfc_repository.dart';
import 'nfc_providers.dart';
import 'nfc_screen.dart' show tapMessage;

/// Landing page for `cofre://gasto?t=<uuid>` (tag tapped with the app open
/// or closed). Reached only after the vault is unlocked.
class NfcTapScreen extends ConsumerStatefulWidget {
  const NfcTapScreen({super.key, required this.tagUuid, required this.nonce});
  final String? tagUuid;

  /// One value per physical tag read; see `CofreTagUri.route`.
  final String? nonce;

  /// Reads already turned into an expense in this process.
  static final handledNonces = <String>{};

  @override
  ConsumerState<NfcTapScreen> createState() => _NfcTapScreenState();
}

class _NfcTapScreenState extends ConsumerState<NfcTapScreen> {
  TapResult? _result;

  @override
  void initState() {
    super.initState();
    _register();
  }

  Future<void> _register() async {
    final uuid = widget.tagUuid;
    final nonce = widget.nonce;
    if (nonce != null && !NfcTapScreen.handledNonces.add(nonce)) {
      _result = const TapResult(TapOutcome.duplicate);
      return;
    }
    final result = uuid == null || nonce == null
        ? const TapResult(TapOutcome.unknownTag)
        : await ref
              .read(nfcRepositoryProvider)
              .registerTap(uuid, startedAt: Stopwatch()..start());
    if (!mounted) return;
    if (result.outcome == TapOutcome.created) {
      ref.read(hapticsProvider).light();
    }
    setState(() => _result = result);
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final theme = Theme.of(context);
    final ok = r?.outcome == TapOutcome.created;
    return Scaffold(
      appBar: AppBar(title: const Text('Etiqueta NFC')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: r == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      ok ? Icons.check_circle : Icons.info_outline,
                      size: 64,
                      color: ok
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outline,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      tapMessage(r),
                      key: const Key('tap-message'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 24),
                    if (ok)
                      TextButton(
                        key: const Key('tap-edit'),
                        onPressed: () => context.go('/tx/${r.txId}'),
                        child: const Text('Editar o deshacer'),
                      ),
                    FilledButton(
                      key: const Key('tap-done'),
                      onPressed: () => context.go('/'),
                      child: const Text('Listo'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
