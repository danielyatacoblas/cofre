import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/presentation/appearance_providers.dart';

import '../../../core/db/database.dart';
import '../../../core/format/money.dart';
import 'category_style.dart';
import 'ledger_providers.dart';

/// Values to prefill the form (from OCR review or an NFC template).
class TxDraft {
  const TxDraft({
    this.amountCents,
    this.date,
    this.merchant,
    this.categoryId,
    this.accountId,
    this.note,
    this.source = TxSource.manual,
    this.receiptId,
  });

  final int? amountCents;
  final DateTime? date;
  final String? merchant;
  final int? categoryId;
  final int? accountId;
  final String? note;
  final TxSource source;
  final int? receiptId;
}

/// Create or edit a transaction.
class TxFormScreen extends ConsumerStatefulWidget {
  const TxFormScreen({super.key, this.txId, this.draft});

  final int? txId;
  final TxDraft? draft;

  @override
  ConsumerState<TxFormScreen> createState() => _TxFormScreenState();
}

class _TxFormScreenState extends ConsumerState<TxFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _merchant = TextEditingController();
  final _note = TextEditingController();
  CategoryKind _kind = CategoryKind.expense;
  int? _accountId;
  int? _categoryId;
  DateTime _date = DateTime.now();
  bool _loading = false;
  bool _saving = false;

  bool get _editing => widget.txId != null;

  @override
  void initState() {
    super.initState();
    final d = widget.draft;
    if (d != null) {
      if (d.amountCents != null) {
        _amount.text = (d.amountCents! / 100).toStringAsFixed(2);
      }
      _merchant.text = d.merchant ?? '';
      _note.text = d.note ?? '';
      _date = d.date ?? _date;
      _categoryId = d.categoryId;
      _accountId = d.accountId;
    }
    if (_editing) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final repo = ref.read(ledgerRepositoryProvider);
    final tx = await repo.transaction(widget.txId!);
    if (!mounted || tx == null) return;
    setState(() {
      _amount.text = (tx.amountCents.abs() / 100).toStringAsFixed(2);
      _merchant.text = tx.merchant ?? '';
      _note.text = tx.note ?? '';
      _date = tx.date;
      _accountId = tx.accountId;
      _categoryId = tx.categoryId;
      _kind = tx.amountCents < 0 ? CategoryKind.expense : CategoryKind.income;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final repo = ref.read(ledgerRepositoryProvider);
    final cents = parseMoneyInput(_amount.text)!;
    if (_editing) {
      await repo.updateTransaction(
        id: widget.txId!,
        accountId: _accountId!,
        categoryId: _categoryId!,
        amountCents: cents,
        date: _date,
        merchant: _merchant.text,
        note: _note.text,
      );
    } else {
      await repo.addTransaction(
        accountId: _accountId!,
        categoryId: _categoryId!,
        amountCents: cents,
        date: _date,
        merchant: _merchant.text,
        note: _note.text,
        source: widget.draft?.source ?? TxSource.manual,
        receiptId: widget.draft?.receiptId,
      );
    }
    if (!mounted) return;
    ref.read(hapticsProvider).light();
    context.pop(true);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar movimiento?'),
        content: const Text('No se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('confirm-delete'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(ledgerRepositoryProvider).deleteTransaction(widget.txId!);
    if (mounted) context.pop(true);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider).value ?? const <AccountRow>[];
    final categories =
        ref.watch(categoriesProvider(_kind)).value ?? const <CategoryRow>[];
    if (_accountId == null && accounts.isNotEmpty) {
      _accountId = accounts.first.id;
    }
    if (_categoryId != null &&
        categories.isNotEmpty &&
        !categories.any((c) => c.id == _categoryId)) {
      // Draft category belongs to the other kind: switch kind.
      final other = ref
          .watch(
            categoriesProvider(
              _kind == CategoryKind.expense
                  ? CategoryKind.income
                  : CategoryKind.expense,
            ),
          )
          .value;
      if (other != null && other.any((c) => c.id == _categoryId)) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => setState(
            () => _kind = _kind == CategoryKind.expense
                ? CategoryKind.income
                : CategoryKind.expense,
          ),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Editar movimiento' : 'Nuevo movimiento'),
        actions: [
          if (_editing)
            IconButton(
              key: const Key('tx-delete'),
              tooltip: 'Eliminar',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SegmentedButton<CategoryKind>(
                    key: const Key('tx-kind'),
                    segments: const [
                      ButtonSegment(
                        value: CategoryKind.expense,
                        label: Text('Gasto'),
                        icon: Icon(Icons.remove),
                      ),
                      ButtonSegment(
                        value: CategoryKind.income,
                        label: Text('Ingreso'),
                        icon: Icon(Icons.add),
                      ),
                    ],
                    selected: {_kind},
                    onSelectionChanged: (s) => setState(() {
                      ref.read(hapticsProvider).selection();
                      _kind = s.first;
                      _categoryId = null;
                    }),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('tx-amount'),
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
                    key: const Key('tx-category'),
                    isExpanded: true,
                    initialValue: categories.any((c) => c.id == _categoryId)
                        ? _categoryId
                        : null,
                    decoration: const InputDecoration(labelText: 'Categoría'),
                    items: [
                      for (final c in categories)
                        DropdownMenuItem(
                          value: c.id,
                          child: Row(
                            children: [
                              Icon(iconFor(c), color: colorFor(c), size: 20),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  c.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      ref.read(hapticsProvider).selection();
                      setState(() => _categoryId = v);
                    },
                    validator: (v) => v == null ? 'Elige una categoría' : null,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    key: const Key('tx-account'),
                    isExpanded: true,
                    initialValue: accounts.any((a) => a.id == _accountId)
                        ? _accountId
                        : null,
                    decoration: const InputDecoration(labelText: 'Cuenta'),
                    items: [
                      for (final a in accounts)
                        DropdownMenuItem(
                          value: a.id,
                          child: Text(a.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _accountId = v),
                    validator: (v) => v == null ? 'Elige una cuenta' : null,
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    key: const Key('tx-date'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event),
                    title: const Text('Fecha'),
                    subtitle: Text(formatDay(_date)),
                    onTap: _pickDate,
                  ),
                  TextFormField(
                    key: const Key('tx-merchant'),
                    controller: _merchant,
                    decoration: const InputDecoration(
                      labelText: 'Comercio (opcional)',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('tx-note'),
                    controller: _note,
                    decoration: const InputDecoration(
                      labelText: 'Nota (opcional)',
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    key: const Key('tx-save'),
                    onPressed: _saving ? null : _save,
                    child: const Text('Guardar'),
                  ),
                ],
              ),
            ),
    );
  }
}
