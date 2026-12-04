import 'package:cofre/app/localizations.dart';
import 'package:cofre/app/theme.dart';
import 'package:cofre/core/db/database.dart';
import 'package:cofre/features/ledger/data/seed.dart';
import 'package:cofre/features/ledger/presentation/ledger_providers.dart';
import 'package:cofre/features/vault/presentation/vault_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// Fixed "today" for deterministic demo data and goldens.
final demoNow = DateTime(2026, 12, 3);

class _FixedMonth extends SelectedMonth {
  @override
  DateTime build() => DateTime(demoNow.year, demoNow.month);
}

/// In-memory database with defaults (and optionally demo data).
Future<AppDatabase> openTestDb(WidgetTester tester, {bool demo = true}) async {
  await initializeDateFormatting('es');
  final db = AppDatabase.memory();
  await tester.runAsync(
    () => demo ? seedDemoData(db, now: demoNow) : seedDefaults(db),
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
  });
  return db;
}

List<Override> dbOverrides(AppDatabase db) => [
  databaseProvider.overrideWithValue(db),
  selectedMonthProvider.overrideWith(_FixedMonth.new),
];

/// Pumps [screen] inside a router so push/pop work. Extra routes can be
/// given to observe navigation.
Future<GoRouter> pumpScreen(
  WidgetTester tester,
  AppDatabase db,
  Widget screen, {
  List<RouteBase> extraRoutes = const [],
  Brightness brightness = Brightness.light,
  Size? size,
  TextScaler? textScaler,
  List<Override> overrides = const [],
}) async {
  if (size != null) {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => screen),
      ...extraRoutes,
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...dbOverrides(db), ...overrides],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: const [CofreMaterialLocalizations.delegate],
        theme: buildTheme(brightness),
        routerConfig: router,
        builder: (context, child) =>
            withTextScaler(context, child!, textScaler),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

/// Applies [scaler] (if any) below the app's own MediaQuery.
Widget withTextScaler(BuildContext context, Widget child, TextScaler? scaler) =>
    scaler == null
    ? child
    : MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scaler),
        child: child,
      );
