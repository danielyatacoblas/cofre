import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/presentation/appearance_providers.dart';

import '../../../core/db/database.dart';
import '../../../core/design/tokens.dart';
import '../../../core/format/money.dart';
import '../../ledger/presentation/category_style.dart';
import '../../ledger/presentation/ledger_providers.dart';
import '../../settings/data/metrics_repository.dart';
import '../../vault/presentation/vault_controller.dart';
import '../domain/receipt_service.dart';
import 'receipt_providers.dart';

/// Below this, a field is highlighted for the user to check.
const lowConfidence = 0.6;

/// Review what OCR read before anything is saved.
class ReceiptReviewScreen extends ConsumerStatefulWidget {
  const ReceiptReviewScreen({super.key, required this.scan});
  final ReceiptScan scan;

  @override
  ConsumerState<ReceiptReviewScreen> createState() =>
      _ReceiptReviewScreenState();
}

class _ReceiptReviewScreenState extends ConsumerState<ReceiptReviewScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _merchant;
  late DateTime _date;
  int? _categoryId;
  int? _accountId;
  bool _keepImage = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.scan.parsed;
    _amount = TextEditingController(
      text: p.totalCents == null
          ? ''
          : (p.totalCents! / 100).toStringAsFixed(2),
    );
    _merchant = TextEditingController(text: p.merchant ?? '');
    _date = p.date ?? DateTime.now();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final suggested = await ref
          .read(receiptRepositoryProvider)
          .suggestCategory(p.merchant);
      if (mounted && suggested != null && _categoryId == null) {
        setState(() => _categoryId = suggested);
      }
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final scan = widget.scan;
    final db = ref.read(databaseProvider);
    await db.transaction(() async {
      final receiptId = await ref
          .read(receiptRepositoryProvider)
          .save(
            ocrText: scan.ocrText,
            parsed: scan.parsed,
            ocrMs: scan.ocrMs,
            image: _keepImage ? scan.image : null,
          );
      await ref
          .read(ledgerRepositoryProvider)
          .addTransaction(
            accountId: _accountId!,
            categoryId: _categoryId!,
            amountCents: parseMoneyInput(_amount.text)!,
            date: _date,
            merchant: _merchant.text,
            source: TxSource.ocr,
            receiptId: receiptId,
          );
      await MetricsRepository(db).record('ocr_ms', scan.ocrMs);
    });
    if (!mounted) return;
    ref.read(hapticsProvider).light();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Gasto guardado.')));
    context.go('/tx');
  }

  InputDecoration _decoration(String label, double confidence, bool found) {
    final warn = !found || confidence < lowConfidence;
    final color = context.palette.warning;
    return InputDecoration(
      labelText: label,
      helperText: !found
          ? 'No se leyó: complétalo'
          : warn
          ? 'Revisa este dato'
          : 'Leído del recibo',
      helperStyle: warn ? TextStyle(color: color) : null,
      enabledBorder: warn
          ? OutlineInputBorder(borderSide: BorderSide(color: color, width: 2))
          : null,
      suffixIcon: Icon(
        warn ? Icons.warning_amber : Icons.check_circle_outline,
        color: warn ? color : context.palette.positive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.scan.parsed;
    final accounts = ref.watch(accountsProvider).value ?? const <AccountRow>[];
    final categories =
        ref.watch(categoriesProvider(CategoryKind.expense)).value ??
        const <CategoryRow>[];
    if (_accountId == null && accounts.isNotEmpty) {
      _accountId = accounts.first.id;
    }
    final dateWarn = p.date == null || p.dateConfidence < lowConfidence;

    return Scaffold(
      appBar: AppBar(title: const Text('Revisar recibo')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                widget.scan.image,
                height: 180,
                fit: BoxFit.cover,
                semanticLabel: 'Foto del recibo',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Leído en el equipo en ${widget.scan.ocrMs} ms',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('review-amount'),
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: _decoration(
                'Total (S/)',
                p.totalConfidence,
                p.totalCents != null,
              ),
              validator: (v) => parseMoneyInput(v ?? '') == null
                  ? 'Ingresa el total del recibo'
                  : null,
            ),
            const SizedBox(height: 16),
            ListTile(
              key: const Key('review-date'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.event,
                color: dateWarn ? context.palette.warning : null,
              ),
              title: Text(formatDay(_date)),
              subtitle: Text(
                p.date == null
                    ? 'No se leyó la fecha: se usa hoy'
                    : dateWarn
                    ? 'Revisa la fecha'
                    : 'Fecha leída del recibo',
              ),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now().add(const Duration(days: 1)),
                );
                if (picked != null) setState(() => _date = picked);
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              key: const Key('review-merchant'),
              controller: _merchant,
              decoration: _decoration(
                'Comercio',
                p.merchantConfidence,
                p.merchant != null,
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              key: ValueKey('review-category-$_categoryId'),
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
                        Text(c.name),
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
              key: const Key('review-account'),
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
            const SizedBox(height: 8),
            SwitchListTile(
              key: const Key('review-keep-image'),
              contentPadding: EdgeInsets.zero,
              value: _keepImage,
              onChanged: (v) => setState(() => _keepImage = v),
              title: const Text('Guardar la foto'),
              subtitle: const Text(
                'Cifrada dentro de la bóveda. Si no, se descarta.',
              ),
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Texto reconocido'),
              children: [
                SelectableText(
                  widget.scan.ocrText.isEmpty ? '(vacío)' : widget.scan.ocrText,
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('review-save'),
              onPressed: _saving ? null : _save,
              child: const Text('Guardar gasto'),
            ),
          ],
        ),
      ),
    );
  }
}
