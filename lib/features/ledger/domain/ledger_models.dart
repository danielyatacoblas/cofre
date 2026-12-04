import '../../../core/db/database.dart';

/// First day of the month containing [d], local time.
DateTime monthOf(DateTime d) => DateTime(d.year, d.month);

DateTime nextMonth(DateTime month) => DateTime(month.year, month.month + 1);

DateTime previousMonth(DateTime month) => DateTime(month.year, month.month - 1);

/// A transaction joined with its account and category.
class TxView {
  const TxView({
    required this.tx,
    required this.account,
    required this.category,
  });
  final TxRow tx;
  final AccountRow account;
  final CategoryRow category;

  bool get isExpense => tx.amountCents < 0;
}

class CategoryTotal {
  const CategoryTotal({required this.category, required this.totalCents});
  final CategoryRow category;

  /// Positive amount spent (or earned) in the category.
  final int totalCents;
}

class MonthSummary {
  const MonthSummary({
    required this.month,
    required this.incomeCents,
    required this.expenseCents,
    required this.byCategory,
  });

  final DateTime month;
  final int incomeCents;

  /// Positive number.
  final int expenseCents;

  /// Expenses per category, largest first.
  final List<CategoryTotal> byCategory;

  int get balanceCents => incomeCents - expenseCents;

  static MonthSummary empty(DateTime month) => MonthSummary(
    month: month,
    incomeCents: 0,
    expenseCents: 0,
    byCategory: const [],
  );
}

enum BudgetStatus { ok, warning, over }

class BudgetProgress {
  const BudgetProgress({
    required this.category,
    required this.limitCents,
    required this.spentCents,
  });

  final CategoryRow category;

  /// Null when no budget is set for the category this month.
  final int? limitCents;
  final int spentCents;

  /// Share of the budget used; 0 when there is no limit.
  double get ratio {
    final limit = limitCents;
    if (limit == null || limit <= 0) return 0;
    return spentCents / limit;
  }

  int? get remainingCents =>
      limitCents == null ? null : limitCents! - spentCents;

  BudgetStatus get status {
    if (limitCents == null) return BudgetStatus.ok;
    if (ratio > 1) return BudgetStatus.over;
    if (ratio >= 0.8) return BudgetStatus.warning;
    return BudgetStatus.ok;
  }
}

/// Filters for the transaction list. Records give value equality, so the
/// filter can key a Riverpod family.
typedef TxFilter = ({DateTime month, int? accountId, int? categoryId});
