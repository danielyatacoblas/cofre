import 'package:cofre/app/localizations.dart';
import 'package:cofre/app/theme.dart';
import 'package:cofre/core/format/money.dart';
import 'package:cofre/features/insights/presentation/home_screen.dart';
import 'package:cofre/features/nfc/presentation/nfc_providers.dart';
import 'package:cofre/features/nfc/presentation/nfc_screen.dart';
import 'package:cofre/features/receipts/presentation/receipt_providers.dart';
import 'package:cofre/features/receipts/presentation/scan_screen.dart';
import 'package:cofre/features/ledger/presentation/budgets_screen.dart';
import 'package:cofre/features/ledger/presentation/transactions_screen.dart';
import 'package:cofre/features/ledger/presentation/tx_form_screen.dart';
import 'package:cofre/features/settings/presentation/settings_screen.dart';
import 'package:cofre/features/vault/presentation/onboarding_screen.dart';
import 'package:cofre/features/vault/presentation/unlock_screen.dart';
import 'package:cofre/features/vault/presentation/vault_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/nfc/nfc_screens_test.dart' show addTemplate;
import '../features/receipts/receipt_screens_test.dart' show FakeCapture;
import '../features/vault/vault_screens_test.dart' show ScriptedVaultController;
import '../support/fake_nfc.dart';
import '../support/harness.dart';

const _smallPhone = Size(360, 690);
const _largeText = TextScaler.linear(2.0);

/// Screens that live behind the vault (need the demo database).
final _vaultScreens = <String, Widget Function()>{
  'home': () => const HomeScreen(animateChart: false),
  'transactions': () => const TransactionsScreen(),
  'tx form': () => const TxFormScreen(),
  'budgets': () => const BudgetsScreen(),
  'settings': () => const SettingsScreen(),
  'nfc': () => const NfcScreen(),
  'scan': () => const ScanScreen(),
};

/// Screens shown before the vault opens.
final _authScreens = <String, Widget Function()>{
  'unlock': () => const UnlockScreen(autoPrompt: false),
  'onboarding': () => const OnboardingScreen(),
};

Future<void> _pumpAuth(
  WidgetTester tester,
  Widget screen, {
  Brightness brightness = Brightness.light,
  Size size = _smallPhone,
  TextScaler? textScaler,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        vaultControllerProvider.overrideWith(
          () => ScriptedVaultController(const VaultState(VaultStatus.locked)),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: const [CofreMaterialLocalizations.delegate],
        theme: buildTheme(brightness),
        builder: (context, child) =>
            withTextScaler(context, child!, textScaler),
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pump(
  WidgetTester tester,
  String name, {
  Brightness brightness = Brightness.light,
  TextScaler? textScaler,
}) async {
  final auth = _authScreens[name];
  if (auth != null) {
    await _pumpAuth(
      tester,
      auth(),
      brightness: brightness,
      textScaler: textScaler,
    );
    return;
  }
  final db = await openTestDb(tester);
  // A template so the NFC row actions are on screen.
  if (name == 'nfc') await addTemplate(tester, db);
  await pumpScreen(
    tester,
    db,
    _vaultScreens[name]!(),
    brightness: brightness,
    size: _smallPhone,
    textScaler: textScaler,
    overrides: [
      nfcTagServiceProvider.overrideWithValue(FakeNfcService()),
      receiptCaptureProvider.overrideWithValue(FakeCapture(null)),
    ],
  );
}

/// Scrolls every vertical list to its end so lazily built rows are laid
/// out (and any overflow in them is reported).
Future<void> _scrollThrough(WidgetTester tester) async {
  final scrollables = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
  );
  for (final element in scrollables.evaluate().toList()) {
    final state = (element as StatefulElement).state as ScrollableState;
    final position = state.position;
    while (position.pixels < position.maxScrollExtent) {
      position.jumpTo(
        (position.pixels + position.viewportDimension * 0.8).clamp(
          0,
          position.maxScrollExtent,
        ),
      );
      await tester.pump();
    }
  }
}

void main() {
  final allScreens = [..._authScreens.keys, ..._vaultScreens.keys];

  group('text at 200 %', () {
    for (final name in allScreens) {
      testWidgets('$name does not overflow on a 360x690 phone', (tester) async {
        await _pump(tester, name, textScaler: _largeText);
        await _scrollThrough(tester);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('onboarding phrase step does not overflow', (tester) async {
      await _pump(tester, 'onboarding', textScaler: _largeText);
      await tester.tap(find.byKey(const Key('onboarding-start')));
      await tester.pumpAndSettle();
      await _scrollThrough(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('guidelines', () {
    for (final name in allScreens) {
      testWidgets('$name meets tap target and label guidelines', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, name);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });

      for (final brightness in Brightness.values) {
        testWidgets('$name meets text contrast (${brightness.name})', (
          tester,
        ) async {
          final handle = tester.ensureSemantics();
          await _pump(tester, name, brightness: brightness);
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        });
      }
    }
  });

  group('screen reader', () {
    test('amounts read as whole numbers in Spanish', () {
      expect(spokenMoney(323366), '3233 soles con 66 céntimos');
      expect(spokenMoney(100), '1 sol');
      expect(spokenMoney(-4501), 'menos 45 soles con 1 céntimo');
      expect(spokenMoney(2000, signed: true), 'más 20 soles');
      expect(spokenMoney(150, currency: 'USD'), '1 dólar con 50 centavos');
    });

    testWidgets('balance card reads label and amount as one phrase', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, 'home');
      final label = tester
          .getSemantics(find.byKey(const Key('home-balance')))
          .label;
      expect(
        label,
        matches(
          RegExp(
            r'^Saldo del mes, (menos )?\d+ soles?( con \d+ céntimos?)?$',
            multiLine: true,
          ),
        ),
      );
      expect(label, contains('Ingresos, '));
      // No symbols or digit groups that TalkBack would spell out.
      expect(label, isNot(contains('S/')));
      handle.dispose();
    });

    testWidgets('vault copy promises biometrics only, never a PIN', (
      tester,
    ) async {
      await _pump(tester, 'onboarding');
      expect(find.textContaining('huella o tu rostro'), findsOneWidget);
      expect(find.textContaining('PIN'), findsNothing);
    });

    testWidgets('icon-only buttons have Spanish tooltips', (tester) async {
      await _pump(tester, 'home');
      for (final button in tester.widgetList<IconButton>(
        find.byType(IconButton),
      )) {
        expect(button.tooltip, isNotEmpty);
      }
    });
  });
}
