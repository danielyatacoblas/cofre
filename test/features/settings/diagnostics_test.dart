import 'dart:io';

import 'package:cofre/features/settings/data/metrics_repository.dart';
import 'package:cofre/features/settings/domain/diagnostics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('encryption overhead benchmark runs on both databases', () async {
    final dir = await Directory.systemTemp.createTemp('cofre_bench');
    addTearDown(() => dir.delete(recursive: true));
    final o = await measureEncryptionOverhead(dir, rows: 300, repeats: 3);
    expect(o.rows, 300);
    expect(o.plainMs, greaterThan(0));
    expect(o.encryptedMs, greaterThan(0));
    expect(describeOverhead(o), contains('300 filas'));
    expect(dir.listSync(), isEmpty);
  });

  test('describeStats', () {
    expect(describeStats(null, 'OCR'), 'OCR: sin muestras');
    expect(
      describeStats(
        const MetricStats(kind: 'x', count: 3, p50: 5, p95: 9),
        'OCR',
      ),
      'OCR: p50 5 ms · p95 9 ms · n=3',
    );
  });

  test('cold start value is taken once', () {
    ColdStart.firstUnlockFrameMs = 321;
    expect(ColdStart.take(), 321);
    expect(ColdStart.take(), isNull);
  });
}
