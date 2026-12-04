@Tags(['golden'])
library;

import 'package:cofre/features/receipts/presentation/review_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/receipts/receipt_screens_test.dart' show demoScan;
import '../support/harness.dart';
import 'ledger_golden_test.dart' show sizes;

void main() {
  for (final size in sizes.entries) {
    for (final brightness in const [Brightness.dark]) {
      final name = 'review_${size.key}_${brightness.name}';
      testWidgets('golden $name', (tester) async {
        final db = await openTestDb(tester, demo: false);
        await pumpScreen(
          tester,
          db,
          ReceiptReviewScreen(scan: demoScan()),
          brightness: brightness,
          size: size.value,
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('files/$name.png'),
        );
      });
    }
  }
}
