import 'dart:math';

import '../../../core/db/database.dart';
import '../domain/ledger_models.dart';
import 'ledger_repository.dart';

const _expense = [
  ('Comida', 'restaurant', 0xFFE07A5F),
  ('Supermercado', 'cart', 0xFF3D9970),
  ('Transporte', 'bus', 0xFF4C6EF5),
  ('Salud', 'health', 0xFFD6336C),
  ('Hogar', 'home', 0xFF8D6E63),
  ('Ocio', 'movie', 0xFFF59F00),
  ('Servicios', 'bolt', 0xFF15AABF),
  ('Otros gastos', 'more', 0xFF868E96),
];

/// Keyword → category rules used to suggest a category for a scanned
/// receipt. Matching is case-insensitive substring on the merchant name.
const _merchantRules = [
  ('cafe', 'Comida'),
  ('restaurant', 'Comida'),
  ('polleria', 'Comida'),
  ('chifa', 'Comida'),
  ('menu', 'Comida'),
  ('panaderia', 'Comida'),
  ('market', 'Supermercado'),
  ('supermercado', 'Supermercado'),
  ('bodega', 'Supermercado'),
  ('minimarket', 'Supermercado'),
  ('grifo', 'Transporte'),
  ('taxi', 'Transporte'),
  ('estacion', 'Transporte'),
  ('botica', 'Salud'),
  ('farmacia', 'Salud'),
  ('clinica', 'Salud'),
  ('ferreteria', 'Hogar'),
  ('cine', 'Ocio'),
  ('libreria', 'Ocio'),
];

const _income = [
  ('Sueldo', 'work', 0xFF2F9E44),
  ('Otros ingresos', 'savings', 0xFF5C940D),
];

/// Creates the default accounts and categories on a brand-new vault.
Future<void> seedDefaults(AppDatabase db) async {
  final repo = LedgerRepository(db);
  if ((await repo.categories()).isNotEmpty) return;
  await db.transaction(() async {
    for (final (name, icon, color) in _expense) {
      await repo.addCategory(
        name: name,
        icon: icon,
        color: color,
        kind: CategoryKind.expense,
      );
    }
    for (final (name, icon, color) in _income) {
      await repo.addCategory(
        name: name,
        icon: icon,
        color: color,
        kind: CategoryKind.income,
      );
    }
    final byName = {for (final c in await repo.categories()) c.name: c.id};
    for (final (pattern, category) in _merchantRules) {
      await db
          .into(db.merchantRules)
          .insert(
            MerchantRulesCompanion.insert(
              pattern: pattern,
              categoryId: byName[category]!,
            ),
          );
    }
    await repo.addAccount(name: 'Efectivo', kind: AccountKind.cash);
    await repo.addAccount(name: 'Cuenta sueldo', kind: AccountKind.bank);
  });
}

/// Fictional demo data for screenshots and the portfolio video. Every
/// merchant is invented.
Future<void> seedDemoData(AppDatabase db, {DateTime? now, int seed = 7}) async {
  await seedDefaults(db);
  final repo = LedgerRepository(db);
  final rng = Random(seed);
  final today = now ?? DateTime.now();
  final cats = {for (final c in await repo.categories()) c.name: c.id};
  final accounts = await repo.watchAccounts().first;
  final cash = accounts.first.id;
  final bank = accounts.length > 1 ? accounts[1].id : cash;

  const merchants = {
    'Comida': [
      'Cafetería La Esquina',
      'Pollería Don Ernesto',
      'Menú Doña Rosa',
    ],
    'Supermercado': ['Market Central', 'Bodega El Sol'],
    'Transporte': ['Taxi App', 'Grifo Andino', 'Metropolitano'],
    'Salud': ['Botica Bienestar'],
    'Hogar': ['Ferretería El Clavo'],
    'Ocio': ['Cine Estelar', 'Librería Páginas'],
    'Servicios': ['Luz del Valle', 'Agua Clara', 'Fibra Total'],
  };

  await db.transaction(() async {
    for (var back = 0; back < 2; back++) {
      final month = DateTime(today.year, today.month - back);
      final lastDay = back == 0
          ? today.day
          : DateTime(month.year, month.month + 1, 0).day;
      await repo.addTransaction(
        accountId: bank,
        categoryId: cats['Sueldo']!,
        amountCents: 420000,
        date: DateTime(month.year, month.month, 1),
        merchant: 'Empresa Demo SAC',
      );
      for (var i = 0; i < 18; i++) {
        final entry = merchants.entries.elementAt(
          rng.nextInt(merchants.length),
        );
        final day = 1 + rng.nextInt(lastDay);
        final base = switch (entry.key) {
          'Supermercado' => 9000,
          'Servicios' => 12000,
          'Hogar' => 6000,
          'Transporte' => 1500,
          _ => 2500,
        };
        await repo.addTransaction(
          accountId: rng.nextBool() ? cash : bank,
          categoryId: cats[entry.key]!,
          amountCents: base ~/ 2 + rng.nextInt(base),
          date: DateTime(month.year, month.month, day),
          merchant: entry.value[rng.nextInt(entry.value.length)],
        );
      }
    }
    final m = monthOf(today);
    await repo.setBudget(cats['Comida']!, m, 40000);
    await repo.setBudget(cats['Supermercado']!, m, 50000);
    await repo.setBudget(cats['Transporte']!, m, 12000);
    await repo.setBudget(cats['Ocio']!, m, 10000);
  });
}
