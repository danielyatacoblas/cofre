import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../core/format/money.dart';
import '../../ledger/domain/ledger_models.dart';
import '../../ledger/presentation/category_style.dart';
import '../../ledger/presentation/ledger_providers.dart';
import '../../ledger/presentation/transactions_screen.dart' show TxTile;
import '../../ledger/presentation/widgets.dart';
import '../../vault/presentation/vault_controller.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, this.animateChart = true});

  /// Disabled in golden tests.
  final bool animateChart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(monthSummaryProvider);
    final month = ref.watch(selectedMonthProvider);
    final recent = ref.watch(
      transactionsProvider((month: month, accountId: null, categoryId: null)),
    );
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AsyncBody(
          value: summary,
          data: (s) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tu bóveda', style: text.labelMedium),
                        Text('Cofre', style: text.headlineMedium),
                      ],
                    ),
                  ),
                  CircleIconButton(
                    tooltip: 'Bloquear',
                    icon: Icons.lock_outline_rounded,
                    onPressed: () =>
                        ref.read(vaultControllerProvider.notifier).lock(),
                  ),
                ],
              ),
              const SizedBox(height: CofreSpace.xs),
              const Align(
                alignment: Alignment.centerLeft,
                child: MonthSelector(),
              ),
              const SizedBox(height: CofreSpace.xs),
              BalanceCard(
                key: const Key('home-balance'),
                label: 'Saldo del mes',
                cents: s.balanceCents,
                animate: animateChart,
                footer: Row(
                  children: [
                    _Flow(
                      label: 'Ingresos',
                      cents: s.incomeCents,
                      icon: Icons.south_west_rounded,
                    ),
                    const SizedBox(width: CofreSpace.sm),
                    _Flow(
                      label: 'Gastos',
                      cents: s.expenseCents,
                      icon: Icons.north_east_rounded,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: CofreSpace.md),
              const _QuickActions(),
              SectionHeader(
                'Gasto por categoría',
                action: TextButton(
                  onPressed: () => context.go('/budgets'),
                  child: const Text('Presupuestos'),
                ),
              ),
              _CategoryRings(summary: s, animate: animateChart),
              SectionHeader(
                'Últimos movimientos',
                action: TextButton(
                  onPressed: () => context.go('/tx'),
                  child: const Text('Ver todos'),
                ),
              ),
              ...switch (recent.value) {
                final list? when list.isNotEmpty => [
                  for (final t in list.take(4))
                    Padding(
                      padding: const EdgeInsets.only(bottom: CofreSpace.xs),
                      child: TxTile(view: t),
                    ),
                ],
                _ => [
                  Text(
                    'Aún no hay movimientos este mes.',
                    style: text.bodySmall,
                  ),
                ],
              },
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('home-add'),
        onPressed: () => context.push('/tx/new'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Gasto'),
      ),
    );
  }
}

class _Flow extends StatelessWidget {
  const _Flow({required this.label, required this.cents, required this.icon});
  final String label;
  final int cents;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Semantics(
        label: '$label, ${spokenMoney(cents)}',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: CofreColors.indigoDeep.withValues(alpha: 0.28),
            borderRadius: CofreRadius.tile,
          ),
          child: Row(
            children: [
              Icon(icon, size: 16, color: CofreColors.onGradient),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: text.labelSmall?.copyWith(
                        color: CofreColors.onGradient.withValues(alpha: 0.85),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatMoney(cents),
                        style: text.titleSmall?.copyWith(
                          color: CofreColors.onGradient,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    Widget action(IconData icon, String label, String route, Key key) =>
        Expanded(
          child: FilledButton.icon(
            key: key,
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.surface,
              foregroundColor: context.palette.textPrimary,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            onPressed: () => context.push(route),
            icon: Icon(icon, size: 20, color: context.palette.accentInk),
            label: Text(label, overflow: TextOverflow.ellipsis),
          ),
        );
    return Row(
      children: [
        action(
          Icons.document_scanner_outlined,
          'Escanear recibo',
          '/scan',
          const Key('home-scan'),
        ),
        const SizedBox(width: CofreSpace.sm),
        action(Icons.nfc_rounded, 'Etiquetas', '/nfc', const Key('home-nfc')),
      ],
    );
  }
}

class _CategoryRings extends StatelessWidget {
  const _CategoryRings({required this.summary, required this.animate});
  final MonthSummary summary;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (summary.byCategory.isEmpty) {
      return SurfaceCard(
        child: EmptyState(
          key: const Key('home-empty-analytics'),
          art: CofreArt.ledger,
          artSize: 112,
          title: 'Sin gastos este mes',
          message: 'Aquí verás en qué se va tu dinero.',
          action: EmptyStateAction(
            'Agregar gasto',
            () => context.push('/tx/new'),
            key: const Key('home-empty-add'),
          ),
        ),
      );
    }
    final total = summary.expenseCents;
    final top = summary.byCategory.take(4).toList();
    return SurfaceCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Semantics(
            label: 'Gráfico de gasto por categoría',
            child: RingsChart(
              size: 132,
              animate: animate,
              total: total.toDouble(),
              segments: [
                for (final c in top)
                  RingSegment(
                    value: c.totalCents.toDouble(),
                    color: colorFor(c.category),
                  ),
              ],
            ),
          ),
          const SizedBox(width: CofreSpace.lg),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Total', style: text.labelSmall),
                MoneyText(total, style: text.titleLarge),
                const SizedBox(height: CofreSpace.xs),
                for (final c in summary.byCategory.take(4))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Dot(colorFor(c.category)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            c.category.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                              color: context.palette.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          '${(c.totalCents * 100 / total).round()} %',
                          style: text.labelMedium,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
