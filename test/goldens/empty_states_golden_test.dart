@Tags(['golden'])
library;

import 'dart:typed_data';

import 'package:cofre/features/ledger/presentation/transactions_screen.dart';
import 'package:cofre/features/receipts/presentation/scan_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/empty_states_test.dart' show scanOverrides;
import '../features/receipts/receipt_screens_test.dart' show FakeCapture;
import '../support/harness.dart';
import 'ledger_golden_test.dart' show sizes;

void main() {
  final size = sizes['small']!;
  for (final brightness in Brightness.values) {
    testWidgets('golden empty_transactions_${brightness.name}', (tester) async {
      final db = await openTestDb(tester, demo: false);
      await pumpScreen(
        tester,
        db,
        const TransactionsScreen(),
        brightness: brightness,
        size: size,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('files/empty_transactions_${brightness.name}.png'),
      );
    });

    testWidgets('golden scan_error_${brightness.name}', (tester) async {
      final db = await openTestDb(tester, demo: false);
      await pumpScreen(
        tester,
        db,
        const ScanScreen(),
        brightness: brightness,
        size: size,
        overrides: scanOverrides(FakeCapture(Uint8List.fromList([1, 2]))),
      );
      await tester.tap(find.byKey(const Key('scan-gallery')));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('files/scan_error_${brightness.name}.png'),
      );
    });
  }
}
