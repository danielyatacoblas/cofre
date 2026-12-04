import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/presentation/appearance_providers.dart';

import '../../../core/db/database.dart';
import '../../../core/format/money.dart';
import '../../../core/platform/nfc_tag_service.dart';
import '../../ledger/presentation/ledger_providers.dart';
import '../domain/nfc_uri.dart';
import 'nfc_providers.dart';

class NfcTemplateFormScreen extends ConsumerStatefulWidget {
  const NfcTemplateFormScreen({super.key});

  @override
  ConsumerState<NfcTemplateFormScreen> createState() =>
      _NfcTemplateFormScreenState();
}

class _NfcTemplateFormScreenState extends ConsumerState<NfcTemplateFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _merchant = TextEditingController();
  int? _categoryId;
  int? _accountId;
  bool _busy = false;
  String? _status;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _merchant.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final template = await ref
        .read(nfcRepositoryProvider)
        .create(
          name: _name.text,
          accountId: _accountId!,
          categoryId: _categoryId!,
          amountCents: parseMoneyInput(_amount.text)!,
          merchant: _merchant.text,
        );
    if (mounted) ref.read(hapticsProvider).light();
    final nfcOn =
        await ref.read(nfcTagServiceProvider).state() == NfcState.enabled;
    if (!nfcOn) {
      if (mounted) context.pop();
      return;
    }
    setState(() => _status = 'Acerca la etiqueta al teléfono…');
    try {
      await ref
          .read(nfcTagServiceProvider)
          .writeUri(CofreTagUri.build(template.tagUuid));
      if (mounted) context.pop();
    } on NfcTagException catch (e) {
      // The template exists; the tag can be written later from the list.
      setState(() {
        _busy = false;
        _status = '${e.message} Puedes escribirla luego desde la lista.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider).value ?? const <AccountRow>[];
    final categories =
        ref.watch(categoriesProvider(CategoryKind.expense)).value ??
        const <CategoryRow>[];
    _accountId ??= accounts.isEmpty ? null : accounts.first.id;
    return Scaffold(
      appBar: AppBar(title: const Text('Nueva etiqueta')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              key: const Key('nfc-name'),
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Nombre (ej. Café de la mañana)',
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Ponle un nombre' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('nfc-amount'),
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Monto',
                prefixText: 'S/ ',
              ),
              validator: (v) => parseMoneyInput(v ?? '') == null
                  ? 'Ingresa un monto mayor a 0'
                  : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              key: const Key('nfc-category'),
              initialValue: _categoryId,
              decoration: const InputDecoration(labelText: 'Categoría'),
              items: [
                for (final c in categories)
                  DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
              onChanged: (v) {
                ref.read(hapticsProvider).selection();
                setState(() => _categoryId = v);
              },
              validator: (v) => v == null ? 'Elige una categoría' : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              key: const Key('nfc-account'),
              initialValue: accounts.any((a) => a.id == _accountId)
                  ? _accountId
                  : null,
              decoration: const InputDecoration(labelText: 'Cuenta'),
              items: [
                for (final a in accounts)
                  DropdownMenuItem(value: a.id, child: Text(a.name)),
              ],
              onChanged: (v) => setState(() => _accountId = v),
              validator: (v) => v == null ? 'Elige una cuenta' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('nfc-merchant'),
              controller: _merchant,
              decoration: const InputDecoration(
                labelText: 'Comercio (opcional)',
              ),
            ),
            const SizedBox(height: 24),
            if (_status != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_status!, key: const Key('nfc-status')),
              ),
            FilledButton.icon(
              key: const Key('nfc-save'),
              onPressed: _busy ? null : _save,
              icon: const Icon(Icons.nfc),
              label: const Text('Guardar y escribir etiqueta'),
            ),
          ],
        ),
      ),
    );
  }
}
