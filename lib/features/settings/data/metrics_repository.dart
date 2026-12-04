import 'package:drift/drift.dart';

import '../../../core/db/database.dart';

/// p50/p95 of a metric, as shown on the Diagnostics screen.
class MetricStats {
  const MetricStats({
    required this.kind,
    required this.count,
    required this.p50,
    required this.p95,
  });

  final String kind;
  final int count;
  final int p50;
  final int p95;
}

/// Nearest-rank percentile of an already sorted list.
int percentile(List<int> sorted, double p) {
  if (sorted.isEmpty) throw ArgumentError('empty list');
  final rank = (p / 100 * sorted.length).ceil().clamp(1, sorted.length);
  return sorted[rank - 1];
}

class MetricsRepository {
  MetricsRepository(this.db);
  final AppDatabase db;

  static const keep = 200;

  Future<void> record(String kind, int value, {DateTime? at}) async {
    await db
        .into(db.metrics)
        .insert(
          MetricsCompanion.insert(
            kind: kind,
            value: value,
            at: at ?? DateTime.now(),
          ),
        );
    // Keep only the latest samples per kind.
    await db.customStatement(
      'DELETE FROM metrics WHERE kind = ? AND id NOT IN '
      '(SELECT id FROM metrics WHERE kind = ? ORDER BY id DESC LIMIT $keep)',
      [kind, kind],
    );
  }

  Future<MetricStats?> stats(String kind) async {
    final rows =
        await (db.select(db.metrics)
              ..where((m) => m.kind.equals(kind))
              ..orderBy([(m) => OrderingTerm.asc(m.value)]))
            .get();
    if (rows.isEmpty) return null;
    final values = [for (final r in rows) r.value];
    return MetricStats(
      kind: kind,
      count: values.length,
      p50: percentile(values, 50),
      p95: percentile(values, 95),
    );
  }
}
