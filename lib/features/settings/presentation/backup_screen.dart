import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/crypto/cofre_archive.dart';
import '../../../core/crypto/key_wrap.dart';
import '../../../core/platform/key_vault.dart';
import '../../vault/presentation/vault_controller.dart';
import '../domain/backup_service.dart';
import 'backup_providers.dart';

String _stamp(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Export/import an encrypted `.cofre` file and the plain CSV.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() async {
    final pass = await showDialog<String>(
      context: context,
      builder: (_) => const _PassphraseDialog(confirm: true),
    );
    if (pass == null) return;
    await _run(() async {
      try {
        final service = await ref.read(backupServiceProvider.future);
        final bytes = await service.export(ref.read(databaseProvider), pass);
        final saved = await ref
            .read(fileGatewayProvider)
            .save('cofre-${_stamp(DateTime.now())}.cofre', bytes);
        if (saved) _snack('Respaldo cifrado guardado.');
      } on KeyAccessCancelledException {
        _snack('Cancelado.');
      }
    });
  }

  Future<void> _import() async {
    final bytes = await ref.read(fileGatewayProvider).pick();
    if (bytes == null || !mounted) return;
    final pass = await showDialog<String>(
      context: context,
      builder: (_) => const _PassphraseDialog(confirm: false),
    );
    if (pass == null) return;
    await _run(() async {
      final service = await ref.read(backupServiceProvider.future);
      final Map<String, dynamic> files;
      try {
        files = await service.inspect(bytes, pass);
      } on WrongPassphraseException {
        _snack('Contraseña incorrecta.');
        return;
      } on CorruptArchiveException {
        _snack('El archivo no es un respaldo válido de Cofre.');
        return;
      }
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('¿Reemplazar la bóveda?'),
          content: const Text(
            'Los datos actuales de este teléfono se reemplazarán por los del '
            'respaldo. No se puede deshacer. La frase de recuperación pasa a '
            'ser la del respaldo.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const Key('import-confirm'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Reemplazar'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      final ctrl = ref.read(vaultControllerProvider.notifier);
      await ctrl.lock();
      try {
        await service.replaceVault(files.cast());
      } catch (_) {
        // Key not stored (e.g. prompt cancelled): current vault untouched.
        _snack('No se importó. Tu bóveda actual sigue intacta.');
      }
      await ctrl.reload();
    });
  }

  Future<void> _csv() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.warning_amber),
        title: const Text('Exportar CSV sin cifrar'),
        content: const Text(
          'El archivo CSV no está cifrado: cualquiera que lo abra verá tus '
          'movimientos. Guárdalo solo en un lugar que controles y bórralo '
          'cuando ya no lo necesites.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('csv-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Entiendo, exportar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() async {
      final csv = await transactionsCsv(ref.read(databaseProvider));
      final saved = await ref
          .read(fileGatewayProvider)
          .save(
            'cofre-movimientos-${_stamp(DateTime.now())}.csv',
            utf8.encode('﻿$csv'),
            mimeType: 'text/csv',
          );
      if (saved) _snack('CSV guardado.');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Respaldo y exportación')),
      body: ListView(
        children: [
          if (_busy) const LinearProgressIndicator(),
          ListTile(
            key: const Key('backup-export'),
            enabled: !_busy,
            leading: const Icon(Icons.lock_outline),
            title: const Text('Exportar respaldo cifrado (.cofre)'),
            subtitle: const Text(
              'Protegido con una contraseña que eliges ahora. Tú decides '
              'dónde guardarlo; Cofre no sube nada.',
            ),
            onTap: _export,
          ),
          ListTile(
            key: const Key('backup-import'),
            enabled: !_busy,
            leading: const Icon(Icons.restore),
            title: const Text('Importar respaldo'),
            subtitle: const Text('Reemplaza la bóveda de este teléfono.'),
            onTap: _import,
          ),
          const Divider(),
          ListTile(
            key: const Key('backup-csv'),
            enabled: !_busy,
            leading: const Icon(Icons.table_view_outlined),
            title: const Text('Exportar CSV (sin cifrar)'),
            subtitle: const Text('Para hojas de cálculo. Lleva advertencia.'),
            onTap: _csv,
          ),
        ],
      ),
    );
  }
}

class _PassphraseDialog extends StatefulWidget {
  const _PassphraseDialog({required this.confirm});
  final bool confirm;

  @override
  State<_PassphraseDialog> createState() => _PassphraseDialogState();
}

class _PassphraseDialogState extends State<_PassphraseDialog> {
  final _formKey = GlobalKey<FormState>();
  final _pass = TextEditingController();
  final _again = TextEditingController();

  @override
  void dispose() {
    _pass.dispose();
    _again.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.confirm ? 'Contraseña del respaldo' : 'Contraseña'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            key: const Key('pass-1'),
            controller: _pass,
            obscureText: true,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Contraseña'),
            validator: (v) =>
                widget.confirm &&
                    (v ?? '').length < CofreArchive.minPassphraseLength
                ? 'Mínimo ${CofreArchive.minPassphraseLength} caracteres'
                : null,
          ),
          if (widget.confirm) ...[
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('pass-2'),
              controller: _again,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Repítela'),
              validator: (v) =>
                  v != _pass.text ? 'Las contraseñas no coinciden' : null,
            ),
            const SizedBox(height: 8),
            const Text(
              'Si la olvidas, el respaldo no se puede abrir.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const Key('pass-ok'),
        onPressed: () {
          if (_formKey.currentState!.validate()) {
            Navigator.pop(context, _pass.text);
          }
        },
        child: const Text('Continuar'),
      ),
    ],
  );
}
