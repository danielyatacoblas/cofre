import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/demo.dart';
import 'core/preferences/preferences_store.dart';
import 'features/ledger/data/seed.dart';
import 'features/settings/data/metrics_repository.dart';
import 'features/settings/presentation/appearance_providers.dart';
import 'features/settings/domain/diagnostics.dart';
import 'features/vault/presentation/vault_controller.dart';

Future<void> main() async {
  ColdStart.sinceMain.start();
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  final demo = kDemoMode ? await prepareDemo() : const <Override>[];
  // Read before runApp so the lock screen already uses the chosen theme.
  final prefsStore = await FilePreferencesStore.open();
  final prefs = await prefsStore.load();
  runApp(
    ProviderScope(
      overrides: [
        ...demo,
        preferencesStoreProvider.overrideWithValue(prefsStore),
        initialPreferencesProvider.overrideWithValue(prefs),
        onVaultOpenedProvider.overrideWithValue((db, unlockMs) async {
          await seedDefaults(db);
          if (kDemoMode) await seedDemoOnce(db);
          final metrics = MetricsRepository(db);
          await metrics.record('unlock_ms', unlockMs);
          final cold = ColdStart.take();
          if (cold != null) await metrics.record('cold_start_ms', cold);
        }),
      ],
      child: const CofreApp(),
    ),
  );
}
