import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/presentation/appearance_providers.dart';

import '../../../core/design/design.dart';
import '../../../core/format/money.dart';
import '../domain/ledger_models.dart';
import 'category_style.dart';
import 'ledger_providers.dart';
import 'widgets.dart';

/// Analytics: spending rings per category plus budget progress.
class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budgets = ref.watch(budgetsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Analítica')),
      body: AsyncBody(
        value: budgets,
        data: (list) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: MonthSelector(),
            ),
            _Overview(list: list),
            const SectionHeader('Presupuestos'),
            if (list.isNotEmpty && list.every((p) => p.limitCents == null))
              Padding(
                padding: const EdgeInsets.only(bottom: CofreSpace.xs),
                child: SurfaceCard(
                  child: EmptyState(
                    key: const Key('budgets-empty'),
                    art: CofreArt.vault,
                    artSize: 112,
                    title: 'Aún no tienes presupuestos',
                    message: 'Fija un límite mensual por categoría.',
                    action: EmptyStateAction(
                      'Crear presupuesto',
                      () => editBudget(context, ref, list.first),
                      key: const Key('budget-create'),
                    ),
                  ),
                ),
              ),
            for (final p in list)
              Padding(
                padding: const EdgeInsets.only(bottom: CofreSpace.xs),
                child: _BudgetTile(progress: p),
              ),
          ],
        ),
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.list});
  final List<BudgetProgress> list;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final spent = [...list.where((b) => b.spentCents > 0)]
      ..sort((a, b) => b.spentCents.compareTo(a.spentCents));
    final total = spent.fold<int>(0, (a, b) => a + b.spentCents);
    if (total == 0) {
      return const SurfaceCard(
        child: EmptyState(
          key: Key('analytics-empty'),
          art: CofreArt.ledger,
          artSize: 112,
          title: 'Sin gastos este mes',
          message: 'La analítica aparece cuando registras gastos.',
        ),
      );
    }
    return SurfaceCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          RingsChart(
            size: 240,
            total: total.toDouble(),
            segments: [
              for (final b in spent.take(4))
                RingSegment(
                  value: b.spentCents.toDouble(),
                  color: colorFor(b.category),
                ),
            ],
            center: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Gastado', style: text.labelSmall),
                MoneyText(total, style: text.titleSmall),
              ],
            ),
          ),
          const SizedBox(height: CofreSpace.md),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final b in spent.take(4))
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Dot(colorFor(b.category)),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        b.category.name,
                        style: text.labelMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Asks for a monthly limit and saves it (empty clears it).
Future<void> editBudget(
  BuildContext context,
  WidgetRef ref,
  BudgetProgress progress,
) async {
  final result = await showDialog<int?>(
    context: context,
    builder: (_) => _BudgetDialog(
      categoryName: progress.category.name,
      initialCents: progress.limitCents,
    ),
  );
  if (result == null) return;
  final repo = ref.read(ledgerRepositoryProvider);
  final month = ref.read(selectedMonthProvider);
  if (result == 0) {
    await repo.clearBudget(progress.category.id, month);
  } else {
    await repo.setBudget(progress.category.id, month, result);
  }
  if (context.mounted) ref.read(hapticsProvider).light();
}

class _BudgetTile extends ConsumerWidget {
  const _BudgetTile({required this.progress});
  final BudgetProgress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final pastel = colorFor(progress.category);
    final statusColor = switch (progress.status) {
      BudgetStatus.ok => pastel,
      BudgetStatus.warning => context.palette.warning,
      BudgetStatus.over => context.palette.negative,
    };
    final limit = progress.limitCents;
    return SurfaceCard(
      key: Key('budget-${progress.category.id}'),
      onTap: () => editBudget(context, ref, progress),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryAvatar(progress.category, radius: 18),
              const SizedBox(width: CofreSpace.sm),
              Expanded(
                child: Text(
                  progress.category.name,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  limit == null
                      ? formatMoney(progress.spentCents)
                      : '${formatMoney(progress.spentCents)} / '
                            '${formatMoney(limit)}',
                  semanticsLabel: limit == null
                      ? 'Gastado ${spokenMoney(progress.spentCents)}'
                      : 'Gastado ${spokenMoney(progress.spentCents)} de '
                            '${spokenMoney(limit)}',
                  style: text.labelMedium,
                  textAlign: TextAlign.end,
                  maxLines: 2,
                ),
              ),
            ],
          ),
          const SizedBox(height: CofreSpace.sm),
          if (limit == null)
            Text('Sin límite · toca para fijar uno', style: text.bodySmall)
          else ...[
            Semantics(
              label: '${(progress.ratio * 100).round()} por ciento usado',
              child: SlimProgress(value: progress.ratio, color: statusColor),
            ),
            const SizedBox(height: 6),
            Text(
              progress.status == BudgetStatus.over
                  ? 'Excedido por ${formatMoney(-progress.remainingCents!)}'
                  : 'Quedan ${formatMoney(progress.remainingCents!)}',
              semanticsLabel: progress.status == BudgetStatus.over
                  ? 'Excedido por ${spokenMoney(-progress.remainingCents!)}'
                  : 'Quedan ${spokenMoney(progress.remainingCents!)}',
              style: text.bodySmall?.copyWith(
                color: progress.status == BudgetStatus.ok
                    ? context.palette.textSecondary
                    : statusColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Owns its controller so it lives until the dialog's exit animation ends.
class _BudgetDialog extends StatefulWidget {
  const _BudgetDialog({required this.categoryName, this.initialCents});
  final String categoryName;
  final int? initialCents;

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  late final _controller = TextEditingController(
    text: widget.initialCents == null
        ? ''
        : (widget.initialCents! / 100).toStringAsFixed(2),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Límite de ${widget.categoryName}'),
    content: TextField(
      key: const Key('budget-input'),
      controller: _controller,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(
        prefixText: 'S/ ',
        helperText: 'Déjalo vacío para quitar el límite',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const Key('budget-save'),
        onPressed: () =>
            Navigator.pop(context, parseMoneyInput(_controller.text) ?? 0),
        child: const Text('Guardar'),
      ),
    ],
  );
}
