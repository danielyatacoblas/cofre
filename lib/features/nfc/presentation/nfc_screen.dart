import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/presentation/appearance_providers.dart';

import '../../../core/db/database.dart';
import '../../../core/design/design.dart';
import '../../../core/format/money.dart';
import '../../../core/platform/nfc_tag_service.dart';
import '../../ledger/presentation/widgets.dart';
import '../data/nfc_repository.dart';
import '../domain/nfc_uri.dart';
import 'nfc_providers.dart';

/// Lists tag templates; read a tag in the app, write, revoke, or use the
/// in-app quick add when the phone has no NFC.
class NfcScreen extends ConsumerWidget {
  const NfcScreen({super.key});

  Future<void> _readTag(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final uri = await ref.read(nfcTagServiceProvider).readUri();
      final sw = Stopwatch()..start();
      final uuid = CofreTagUri.parse(uri);
      if (uuid == null) {
        messenger.showSnackBar(
          const SnackBar(content: Text('No es una etiqueta de Cofre.')),
        );
        return;
      }
      final result = await ref
          .read(nfcRepositoryProvider)
          .registerTap(uuid, startedAt: sw);
      _feel(ref, result);
      messenger.showSnackBar(SnackBar(content: Text(tapMessage(result))));
    } on NfcTagException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _write(
    BuildContext context,
    WidgetRef ref,
    NfcTemplateRow t,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(nfcTagServiceProvider)
          .writeUri(CofreTagUri.build(t.tagUuid));
      messenger.showSnackBar(
        SnackBar(content: Text('Etiqueta «${t.name}» escrita.')),
      );
    } on NfcTagException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _revoke(
    BuildContext context,
    WidgetRef ref,
    NfcTemplateRow t,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Revocar «${t.name}»?'),
        content: const Text(
          'La etiqueta dejará de registrar gastos. Puedes borrarla o '
          'reescribirla con otra plantilla.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('nfc-revoke-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Revocar'),
          ),
        ],
      ),
    );
    if (ok == true) await ref.read(nfcRepositoryProvider).revoke(t.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(nfcStateProvider).value;
    final templates = ref.watch(nfcTemplatesProvider);
    final nfcOn = state == NfcState.enabled;
    return Scaffold(
      appBar: AppBar(title: const Text('Etiquetas NFC')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (state != null && !nfcOn)
            Card(
              key: const Key('nfc-unavailable'),
              child: ListTile(
                leading: const Icon(Icons.nfc),
                title: Text(
                  state == NfcState.disabled
                      ? 'NFC está apagado'
                      : 'Este teléfono no tiene NFC',
                ),
                subtitle: const Text(
                  'Usa el botón ⚡ de cada plantilla para registrar el gasto '
                  'con un toque dentro de la app.',
                ),
              ),
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'La etiqueta guarda solo un código aleatorio. El monto y la '
              'categoría viven cifrados en tu bóveda. Cofre nunca lee '
              'tarjetas bancarias.',
            ),
          ),
          if (nfcOn)
            OutlinedButton.icon(
              key: const Key('nfc-read'),
              onPressed: () => _readTag(context, ref),
              icon: const Icon(Icons.contactless_outlined),
              label: const Text('Leer etiqueta ahora'),
            ),
          const SizedBox(height: 8),
          AsyncBody(
            value: templates,
            data: (list) => list.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: EmptyState(
                      key: const Key('nfc-empty'),
                      art: CofreArt.tag,
                      title: 'Aún no tienes etiquetas',
                      message:
                          'Crea una plantilla, por ejemplo «Café», y '
                          'grábala en una etiqueta.',
                      action: EmptyStateAction(
                        'Crear etiqueta',
                        () => context.push('/nfc/new'),
                        key: const Key('nfc-empty-create'),
                      ),
                    ),
                  )
                : Column(
                    children: [
                      for (final t in list)
                        Card(
                          child: ListTile(
                            key: Key('nfc-template-${t.id}'),
                            leading: const Icon(Icons.nfc),
                            title: Text(t.name),
                            subtitle: Text(
                              '${formatMoney(t.amountCents)}'
                              '${t.lastUsed == null ? '' : ' · último ${formatDay(t.lastUsed!)}'}',
                              semanticsLabel:
                                  '${spokenMoney(t.amountCents)}'
                                  '${t.lastUsed == null ? '' : ', último ${formatDay(t.lastUsed!)}'}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  key: Key('nfc-quick-${t.id}'),
                                  tooltip: 'Registrar ${t.name} ahora',
                                  icon: const Icon(Icons.bolt),
                                  onPressed: () async {
                                    final result = await ref
                                        .read(nfcRepositoryProvider)
                                        .registerTap(t.tagUuid);
                                    _feel(ref, result);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            SnackBar(
                                              content: Text(tapMessage(result)),
                                            ),
                                          );
                                    }
                                  },
                                ),
                                PopupMenuButton<String>(
                                  key: Key('nfc-menu-${t.id}'),
                                  tooltip: 'Más opciones de ${t.name}',
                                  onSelected: (v) => v == 'write'
                                      ? _write(context, ref, t)
                                      : _revoke(context, ref, t),
                                  itemBuilder: (_) => [
                                    if (nfcOn)
                                      const PopupMenuItem(
                                        value: 'write',
                                        child: Text('Escribir etiqueta'),
                                      ),
                                    const PopupMenuItem(
                                      value: 'revoke',
                                      child: Text('Revocar'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('nfc-new'),
        onPressed: () => context.push('/nfc/new'),
        icon: const Icon(Icons.add),
        label: const Text('Plantilla'),
      ),
    );
  }
}

/// Light tap when an expense was logged; nothing for ignored reads.
void _feel(WidgetRef ref, TapResult r) {
  if (r.outcome == TapOutcome.created) {
    ref.read(hapticsProvider).light();
  }
}

String tapMessage(TapResult r) => switch (r.outcome) {
  TapOutcome.created =>
    'Gasto «${r.template!.name}» de ${formatMoney(r.template!.amountCents)} '
        'registrado.',
  TapOutcome.duplicate => 'Este toque ya se registró.',
  TapOutcome.revoked => 'Esta etiqueta fue revocada.',
  TapOutcome.unknownTag => 'Etiqueta desconocida: se ignoró.',
};
