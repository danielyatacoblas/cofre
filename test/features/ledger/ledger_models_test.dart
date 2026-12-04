import 'package:cofre/core/db/database.dart';
import 'package:cofre/core/format/money.dart';
import 'package:cofre/features/ledger/domain/ledger_models.dart';
import 'package:cofre/features/settings/data/metrics_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

const _cat = CategoryRow(
  id: 1,
  name: 'Comida',
  icon: 'restaurant',
  color: 0xFF000000,
  kind: CategoryKind.expense,
);

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  group('money', () {
    test('formatMoney', () {
      expect(formatMoney(123456), 'S/ 1,234.56');
      expect(formatMoney(-1250), '-S/ 12.50');
      expect(formatMoney(5, signed: true), '+S/ 0.05');
      expect(formatMoney(1000, currency: 'USD'), r'US$ 10.00');
    });

    test('parseMoneyInput accepts common formats', () {
      expect(parseMoneyInput('12'), 1200);
      expect(parseMoneyInput('12.5'), 1250);
      expect(parseMoneyInput('12,50'), 1250);
      expect(parseMoneyInput('S/ 1,234.50'), 123450);
      expect(parseMoneyInput('1.234,50'), 123450);
      expect(parseMoneyInput('1,234'), 123400);
      expect(parseMoneyInput('0.99'), 99);
    });

    test('parseMoneyInput rejects empty and zero', () {
      expect(parseMoneyInput(''), isNull);
      expect(parseMoneyInput('abc'), isNull);
      expect(parseMoneyInput('0'), isNull);
      expect(parseMoneyInput('0.00'), isNull);
    });

    test('formatMonth is Spanish and capitalized', () {
      expect(formatMonth(DateTime(2026, 12)), 'Diciembre 2026');
    });
  });

  group('months', () {
    test('month helpers wrap years', () {
      expect(monthOf(DateTime(2026, 12, 31, 23)), DateTime(2026, 12));
      expect(nextMonth(DateTime(2026, 12)), DateTime(2027, 1));
      expect(previousMonth(DateTime(2026, 1)), DateTime(2025, 12));
    });
  });

  group('BudgetProgress', () {
    BudgetProgress p(int? limit, int spent) =>
        BudgetProgress(category: _cat, limitCents: limit, spentCents: spent);

    test('status thresholds', () {
      expect(p(1000, 0).status, BudgetStatus.ok);
      expect(p(1000, 799).status, BudgetStatus.ok);
      expect(p(1000, 800).status, BudgetStatus.warning);
      expect(p(1000, 1000).status, BudgetStatus.warning);
      expect(p(1000, 1001).status, BudgetStatus.over);
      expect(p(null, 99999).status, BudgetStatus.ok);
    });

    test('ratio and remaining', () {
      expect(p(2000, 500).ratio, 0.25);
      expect(p(2000, 500).remainingCents, 1500);
      expect(p(2000, 2500).remainingCents, -500);
      expect(p(null, 10).ratio, 0);
      expect(p(null, 10).remainingCents, isNull);
      expect(p(0, 10).ratio, 0);
    });
  });

  group('percentile', () {
    test('nearest rank', () {
      final v = [for (var i = 1; i <= 100; i++) i];
      expect(percentile(v, 50), 50);
      expect(percentile(v, 95), 95);
      expect(percentile([7], 95), 7);
      expect(percentile([1, 2, 3, 4], 50), 2);
      expect(() => percentile([], 50), throwsArgumentError);
    });
  });
}
