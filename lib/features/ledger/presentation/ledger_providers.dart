import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../vault/presentation/vault_controller.dart';
import '../data/ledger_repository.dart';
import '../domain/ledger_models.dart';

final ledgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => LedgerRepository(ref.watch(databaseProvider)),
);

/// Month shown on Home, Transactions and Budgets.
class SelectedMonth extends Notifier<DateTime> {
  @override
  DateTime build() => monthOf(DateTime.now());

  void set(DateTime month) => state = monthOf(month);
  void next() => state = nextMonth(state);
  void previous() => state = previousMonth(state);
}

final selectedMonthProvider = NotifierProvider<SelectedMonth, DateTime>(
  SelectedMonth.new,
);

final accountsProvider = StreamProvider<List<AccountRow>>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchAccounts(),
);

final categoriesProvider =
    StreamProvider.family<List<CategoryRow>, CategoryKind?>(
      (ref, kind) =>
          ref.watch(ledgerRepositoryProvider).watchCategories(kind: kind),
    );

final transactionsProvider = StreamProvider.family<List<TxView>, TxFilter>(
  (ref, filter) =>
      ref.watch(ledgerRepositoryProvider).watchTransactions(filter),
);

final monthSummaryProvider = StreamProvider<MonthSummary>((ref) {
  final month = ref.watch(selectedMonthProvider);
  return ref.watch(ledgerRepositoryProvider).watchMonthSummary(month);
});

final budgetsProvider = StreamProvider<List<BudgetProgress>>((ref) {
  final month = ref.watch(selectedMonthProvider);
  return ref.watch(ledgerRepositoryProvider).watchBudgets(month);
});
