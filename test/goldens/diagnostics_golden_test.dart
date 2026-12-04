@Tags(['golden'])
library;

import 'package:cofre/features/nfc/presentation/nfc_providers.dart';
import 'package:cofre/features/settings/data/metrics_repository.dart';
import 'package:cofre/features/settings/presentation/diagnostics_screen.dart';
import 'package:cofre/features/vault/presentation/vault_controller.dart';
import 'package:cofre/app/theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_nfc.dart';
import '../support/fakes.dart';
import '../support/harness.dart';
import 'ledger_golden_test.dart' show sizes;

void main() {
  for (final size in sizes.entries) {
    for (final brightness in const [Brightness.dark]) {
      final name = 'diagnostics_${size.key}_${brightness.name}';
      testWidgets('golden $name', (tester) async {
        final db = await openTestDb(tester, demo: false);
        await tester.runAsync(() async {
          final m = MetricsRepository(db);
          for (final v in [38, 41, 45, 52, 70]) {
            await m.record('unlock_ms', v);
          }
          for (final v in [380, 420, 515]) {
            await m.record('ocr_ms', v);
          }
          await m.record('nfc_ms', 95);
        });
        tester.view.physicalSize = size.value * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              ...dbOverrides(db),
              biometricGateProvider.overrideWithValue(FakeBiometricGate()),
              nfcTagServiceProvider.overrideWithValue(FakeNfcService()),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildTheme(brightness),
              home: const DiagnosticsScreen(),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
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
