import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../../../core/crypto/secure_random.dart';
import '../../../core/db/database.dart';
import '../data/metrics_repository.dart';

/// Time from `main()` to the first frame of the unlock screen. Captured once
/// per process and stored after the vault opens.
class ColdStart {
  ColdStart._();
  static final Stopwatch sinceMain = Stopwatch();
  static int? firstUnlockFrameMs;

  static void markUnlockFrame() {
    if (firstUnlockFrameMs == null && sinceMain.isRunning) {
      firstUnlockFrameMs = sinceMain.elapsedMilliseconds;
    }
  }

  /// Returns the pending value once, then forgets it.
  static int? take() {
    final v = firstUnlockFrameMs;
    if (v != null) {
      firstUnlockFrameMs = -1;
      return v >= 0 ? v : null;
    }
    return null;
  }
}

class EncryptionOverhead {
  const EncryptionOverhead({
    required this.rows,
    required this.plainMs,
    required this.encryptedMs,
  });
  final int rows;
  final double plainMs;
  final double encryptedMs;

  double get overheadPct =>
      plainMs == 0 ? 0 : (encryptedMs - plainMs) * 100 / plainMs;
}

/// Runs the same aggregate query on a plain and on an encrypted database
/// with identical synthetic rows (no user data involved).
Future<EncryptionOverhead> measureEncryptionOverhead(
  Directory tmp, {
  int rows = 2000,
  int repeats = 15,
}) async {
  Future<double> run(AppDatabase db) async {
    await db.batch((b) {
      b.insert(
        db.accounts,
        AccountsCompanion.insert(
          name: 'Bench',
          kind: AccountKind.cash,
          currency: 'PEN',
        ),
      );
      b.insert(
        db.categories,
        CategoriesCompanion.insert(
          name: 'Bench',
          icon: 'more',
          color: 0,
          kind: CategoryKind.expense,
        ),
      );
      for (var i = 0; i < rows; i++) {
        b.insert(
          db.transactions,
          TransactionsCompanion.insert(
            accountId: 1,
            categoryId: 1,
            amountCents: -(100 + i % 5000),
            date: DateTime(2026, 1 + i % 12, 1 + i % 28),
            source: TxSource.manual,
            merchant: Value('Comercio ${i % 50}'),
          ),
        );
      }
    });
    // Warm-up, then median of [repeats].
    const q =
        'SELECT strftime(\'%m\', date, \'unixepoch\') m, sum(amount_cents) '
        'FROM transactions GROUP BY m ORDER BY m';
    await db.customSelect(q).get();
    final times = <int>[];
    for (var i = 0; i < repeats; i++) {
      final sw = Stopwatch()..start();
      await db.customSelect(q).get();
      times.add(sw.elapsedMicroseconds);
    }
    times.sort();
    return times[times.length ~/ 2] / 1000;
  }

  final plainFile = File('${tmp.path}${Platform.pathSeparator}bench_plain.db');
  final encFile = File('${tmp.path}${Platform.pathSeparator}bench_enc.db');
  for (final f in [plainFile, encFile]) {
    if (await f.exists()) await f.delete();
  }
  // Plain: same sqlite3mc library, just without a key.
  final plain = AppDatabase(NativeDatabase(plainFile));
  final enc = AppDatabase.openEncrypted(encFile, randomBytes(32));
  try {
    final p = await run(plain);
    final e = await run(enc);
    return EncryptionOverhead(rows: rows, plainMs: p, encryptedMs: e);
  } finally {
    await plain.close();
    await enc.close();
    for (final f in [plainFile, encFile]) {
      if (await f.exists()) await f.delete();
    }
  }
}

/// One line per metric for the Diagnostics screen and the README.
String describeStats(MetricStats? s, String label) => s == null
    ? '$label: sin muestras'
    : '$label: p50 ${s.p50} ms · p95 ${s.p95} ms · n=${s.count}';

String describeOverhead(EncryptionOverhead o) =>
    '${o.rows} filas: sin cifrar ${o.plainMs.toStringAsFixed(2)} ms, '
    'cifrada ${o.encryptedMs.toStringAsFixed(2)} ms '
    '(${o.overheadPct >= 0 ? '+' : ''}${o.overheadPct.toStringAsFixed(0)} %)';
