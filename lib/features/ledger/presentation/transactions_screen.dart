import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/database.dart';
import '../../../core/design/design.dart';
import '../../../core/format/money.dart';
import '../domain/ledger_models.dart';
import 'category_style.dart';
import 'ledger_providers.dart';
import 'widgets.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  int? _accountId;
  int? _categoryId;

  Widget _empty(BuildContext context) {
    if (_accountId != null || _categoryId != null) {
      return EmptyState(
        key: const Key('tx-empty-filtered'),
        art: CofreArt.receipt,
        title: 'Sin resultados',
        message: 'Ningún movimiento coincide con estos filtros.',
        action: EmptyStateAction(
          'Quitar filtros',
          () => setState(() {
            _accountId = null;
            _categoryId = null;
          }),
          key: const Key('tx-clear-filters'),
        ),
      );
    }
    return EmptyState(
      key: const Key('tx-empty-month'),
      art: CofreArt.ledger,
      title: 'Aún no hay movimientos',
      message: 'Este mes está en blanco. Registra tu primer gasto.',
      action: EmptyStateAction(
        'Agregar gasto',
        () => context.push('/tx/new'),
        key: const Key('tx-empty-add'),
        icon: Icons.add_rounded,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final month = ref.watch(selectedMonthProvider);
    final filter = (
      month: month,
      accountId: _accountId,
      categoryId: _categoryId,
    );
    final txs = ref.watch(transactionsProvider(filter));
    final accounts = ref.watch(accountsProvider).value ?? const <AccountRow>[];
    final categories =
        ref.watch(categoriesProvider(null)).value ?? const <CategoryRow>[];

    return Scaffold(
      appBar: AppBar(title: const Text('Movimientos')),
      body: Column(
        children: [
          const MonthSelector(),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _FilterMenu<int>(
                  key: const Key('filter-account'),
                  label: 'Cuenta',
                  value: _accountId,
                  options: {for (final a in accounts) a.id: a.name},
                  onChanged: (v) => setState(() => _accountId = v),
                ),
                const SizedBox(width: 8),
                _FilterMenu<int>(
                  key: const Key('filter-category'),
                  label: 'Categoría',
                  value: _categoryId,
                  options: {for (final c in categories) c.id: c.name},
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: AsyncBody(
              value: txs,
              data: (list) =>
                  list.isEmpty ? _empty(context) : _GroupedList(items: list),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('tx-add'),
        tooltip: 'Nuevo movimiento',
        onPressed: () => context.push('/tx/new'),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _FilterMenu<T> extends StatelessWidget {
  const _FilterMenu({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = value != null;
    return PopupMenuButton<T?>(
      tooltip: label,
      onSelected: onChanged,
      itemBuilder: (_) => [
        PopupMenuItem<T?>(value: null, child: Text('Todas ($label)')),
        for (final e in options.entries)
          PopupMenuItem<T?>(value: e.key, child: Text(e.value)),
      ],
      child: Chip(
        avatar: Icon(selected ? Icons.filter_alt : Icons.filter_alt_outlined),
        label: Text(selected ? options[value] ?? label : label),
      ),
    );
  }
}

class _GroupedList extends StatelessWidget {
  const _GroupedList({required this.items});
  final List<TxView> items;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    DateTime? day;
    for (final t in items) {
      final d = DateTime(t.tx.date.year, t.tx.date.month, t.tx.date.day);
      if (d != day) {
        day = d;
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
            child: Text(
              formatDay(d).toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        );
      }
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: CofreSpace.xs),
          child: TxTile(view: t),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
      children: children,
    );
  }
}

/// A transaction as a pastel card in its category color.
class TxTile extends StatelessWidget {
  const TxTile({super.key, required this.view});
  final TxView view;

  @override
  Widget build(BuildContext context) {
    final tx = view.tx;
    final text = Theme.of(context).textTheme;
    return PastelTile(
      key: Key('tx-${tx.id}'),
      color: colorFor(view.category),
      icon: iconFor(view.category),
      title: tx.merchant ?? view.category.name,
      subtitle: '${view.category.name} · ${view.account.name}',
      badge: switch (tx.source) {
        TxSource.ocr => Icons.document_scanner_outlined,
        TxSource.nfc => Icons.nfc_rounded,
        TxSource.manual => null,
      },
      trailing: Text(
        formatMoney(
          tx.amountCents,
          currency: view.account.currency,
          signed: true,
        ),
        semanticsLabel: spokenMoney(
          tx.amountCents,
          currency: view.account.currency,
          signed: true,
        ),
        style: text.titleSmall?.copyWith(color: CofreColors.onPastel),
      ),
      onTap: () => context.push('/tx/${tx.id}'),
    );
  }
}
