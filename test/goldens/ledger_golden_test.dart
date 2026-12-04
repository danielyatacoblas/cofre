@Tags(['golden'])
library;

import 'package:cofre/features/insights/presentation/home_screen.dart';
import 'package:cofre/features/ledger/presentation/budgets_screen.dart';
import 'package:cofre/features/ledger/presentation/transactions_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

/// Small and large phones, logical pixels.
const sizes = {'small': Size(360, 690), 'large': Size(430, 932)};

void main() {
  final screens = <String, Widget Function()>{
    'home': () => const HomeScreen(animateChart: false),
    'transactions': () => const TransactionsScreen(),
    'budgets': () => const BudgetsScreen(),
  };

  for (final screen in screens.entries) {
    for (final size in sizes.entries) {
      for (final brightness in const [Brightness.dark]) {
        final name = '${screen.key}_${size.key}_${brightness.name}';
        testWidgets('golden $name', (tester) async {
          final db = await openTestDb(tester);
          await pumpScreen(
            tester,
            db,
            screen.value(),
            brightness: brightness,
            size: size.value,
          );
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('files/$name.png'),
          );
        });
      }
    }
  }
}
