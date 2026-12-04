import 'dart:convert';
import 'dart:io';

import 'package:cofre/features/receipts/domain/receipt_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = ReceiptParser();
  final now = DateTime(2026, 12, 3);
  ParsedReceipt parse(String text) => parser.parse(text, now: now);

  group('total', () {
    test('toma la línea TOTAL e ignora subtotal, IGV y vuelto', () {
      final r = parse('''
TIENDA DEMO
SUBTOTAL 10.59
IGV 18% 1.91
TOTAL S/ 12.50
EFECTIVO 20.00
VUELTO 7.50
''');
      expect(r.totalCents, 1250);
      expect(r.totalConfidence, greaterThanOrEqualTo(0.8));
    });

    test('prefiere TOTAL A PAGAR sobre TOTAL previo al descuento', () {
      final r = parse('''
TOTAL 87.80
DESCUENTO 20% -17.56
TOTAL A PAGAR S/ 70.24
PROPINA 7.00
''');
      expect(r.totalCents, 7024);
    });

    test('total en la línea siguiente a la etiqueta', () {
      final r = parse('IMPORTE TOTAL\nS/. 50.00\n');
      expect(r.totalCents, 5000);
      expect(r.totalConfidence, greaterThanOrEqualTo(0.8));
    });

    test('total partido en tres líneas (TOTAL / S/ / monto)', () {
      expect(parse('TOTAL\nS/\n35.00').totalCents, 3500);
    });

    test('decimal con coma', () {
      expect(parse('TOTAL 12,50').totalCents, 1250);
    });

    test('miles con coma y decimal con punto', () {
      expect(parse('TOTAL A PAGAR S/ 1,234.50').totalCents, 123450);
    });

    test('miles con punto y decimal con coma', () {
      expect(parse(r'Total $ 1.234,50').totalCents, 123450);
    });

    test('monedas USD y PEN', () {
      expect(parse('TOTAL USD 120.00').totalCents, 12000);
      expect(parse('TOTAL PEN 50.00').totalCents, 5000);
    });

    test('ruido OCR: T0TAL y espacios dentro del monto', () {
      final r = parse('T0TAL      S/ 27 .40');
      expect(r.totalCents, 2740);
      expect(r.totalConfidence, greaterThanOrEqualTo(0.8));
    });

    test('ruido OCR: letras separadas y O por cero', () {
      expect(parse('T O T A L   S/ 18.9O').totalCents, 1890);
    });

    test('acepta TOTAL INC. IGV e ignora TOTAL ITEMS', () {
      final r = parse('TOTAL ITEMS: 4\nTOTAL INC. IGV S/ 25.00\nVUELTO 25.00');
      expect(r.totalCents, 2500);
    });

    test('sin etiqueta: monto mayor cerca del final con confianza baja', () {
      final r = parse('''
JUGUERIA DEMO
27/11/2026
JUGO 8.00
JUGO 7.00
SANDWICH 9.00
24.00
GRACIAS
''');
      expect(r.totalCents, 2400);
      expect(r.totalConfidence, lessThanOrEqualTo(0.4));
    });

    test('sin montos devuelve null y confianza 0', () {
      final r = parse('HOLA MUNDO\nSIN MONTOS');
      expect(r.totalCents, isNull);
      expect(r.totalConfidence, 0);
    });
  });

  group('fecha', () {
    test('dd/mm/yyyy con etiqueta FECHA', () {
      final r = parse('FECHA: 28/11/2026 HORA: 08:45');
      expect(r.date, DateTime(2026, 11, 28));
      expect(r.dateConfidence, greaterThanOrEqualTo(0.9));
    });

    test('dd-mm-yyyy, dd.mm.yyyy y dd/mm/yy', () {
      expect(parse('15-11-2026').date, DateTime(2026, 11, 15));
      expect(parse('20.11.2026').date, DateTime(2026, 11, 20));
      expect(parse('EMISION: 18/10/26').date, DateTime(2026, 10, 18));
    });

    test('yyyy-mm-dd', () {
      expect(parse('2026-11-30 07:55:12').date, DateTime(2026, 11, 30));
    });

    test('mes abreviado: 02 DIC 2026 y 28-nov-26', () {
      expect(parse('02 DIC 2026').date, DateTime(2026, 12, 2));
      expect(parse('28-nov-26 21:05').date, DateTime(2026, 11, 28));
    });

    test('mes completo: 12 de diciembre de 2025', () {
      expect(
        parse('Lima, 12 de diciembre de 2025').date,
        DateTime(2025, 12, 12),
      );
      expect(parse('1 de Setiembre del 2026').date, DateTime(2026, 9, 1));
    });

    test('día/mes, no mes/día', () {
      expect(parse('05/11/2026').date, DateTime(2026, 11, 5));
      expect(parse('11/28/2026').date, isNull);
    });

    test('descarta fechas inválidas y futuras (> now + 1 día)', () {
      expect(parse('31/02/2026').date, isNull);
      expect(parse('12 DIC 2026').date, isNull);
      expect(parse('04/12/2026').date, DateTime(2026, 12, 4));
    });

    test('prefiere la línea FECHA sobre vencimiento', () {
      final r = parse('VENCIMIENTO: 10/11/2026\nFECHA EMISION: 01/11/2026');
      expect(r.date, DateTime(2026, 11, 1));
    });

    test('fecha ilegible devuelve null', () {
      expect(parse('FECHA: 3?/1l/2O26').date, isNull);
    });
  });

  group('comercio', () {
    test('salta RUC, dirección, teléfono y serie', () {
      final r = parse('''
R.U.C. 20000000001
AV. LOS PINOS 123
TELF: 555-0101
B001-000123
CAFETERIA LA ESQUINA
''');
      expect(r.merchant, 'CAFETERIA LA ESQUINA');
    });

    test('primera línea con S.A.C. se acepta tal cual', () {
      final r = parse('SUPERMERCADOS LA CANASTA S.A.C.\nRUC: 20000000006');
      expect(r.merchant, 'SUPERMERCADOS LA CANASTA S.A.C.');
      expect(r.merchantConfidence, greaterThanOrEqualTo(0.9));
    });

    test('limpia separadores y conserva mayúsculas originales', () {
      final r = parse('=====\n  Panaderia   Dulce Hogar  \nRUC 20000000011');
      expect(r.merchant, 'Panaderia Dulce Hogar');
    });

    test('sin nombre antes de la fecha devuelve null', () {
      final r = parse(
        'RUC 20000000019\nBOLETA B015-0000456\nFECHA: 2/12/2026\n'
        'SERVICIO DE TRANSPORTE\nTOTAL 15.00',
      );
      expect(r.merchant, isNull);
    });

    test('texto vacío', () {
      final r = parse('');
      expect(r.merchant, isNull);
      expect(r.date, isNull);
      expect(r.totalCents, isNull);
    });
  });

  test('precisión sobre 20 fixtures sintéticos', () {
    final dir = 'test_fixtures/receipts';
    final expected = jsonDecode(
      File('$dir/expected.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    var okTotal = 0, okDate = 0, okMerchant = 0;
    final misses = <String>[];
    for (final entry in expected.entries) {
      final exp = entry.value as Map<String, dynamic>;
      final r = parse(File('$dir/${entry.key}.txt').readAsStringSync());
      final expDate = exp['date'] == null
          ? null
          : DateTime.parse(exp['date'] as String);
      if (r.totalCents == exp['totalCents']) {
        okTotal++;
      } else {
        misses.add(
          '${entry.key} total: ${r.totalCents} != ${exp['totalCents']}',
        );
      }
      if (r.date == expDate) {
        okDate++;
      } else {
        misses.add('${entry.key} fecha: ${r.date} != $expDate');
      }
      if (r.merchant == exp['merchant']) {
        okMerchant++;
      } else {
        misses.add(
          '${entry.key} comercio: ${r.merchant} != ${exp['merchant']}',
        );
      }
    }
    final n = expected.length;
    String pct(int ok) => '${(100 * ok / n).toStringAsFixed(0)}% ($ok/$n)';
    // ignore: avoid_print
    print(
      'Precisión total ${pct(okTotal)}, fecha ${pct(okDate)}, '
      'comercio ${pct(okMerchant)}',
    );
    for (final m in misses) {
      // ignore: avoid_print
      print('  fallo $m');
    }
    expect(n, 20);
    expect(okTotal / n, greaterThanOrEqualTo(0.8));
    expect(okDate / n, greaterThanOrEqualTo(0.8));
  });

  test('real ML Kit output with labels and amounts in columns', () {
    // Text recognized on an Android 17 emulator from assets/demo/receipt.jpg.
    final text = File('test_fixtures/receipts/real_mlkit_columns.txt')
        .readAsStringSync();
    final r = const ReceiptParser().parse(text, now: DateTime(2026, 12, 3));
    expect(r.totalCents, 4290);
    expect(r.totalConfidence, greaterThanOrEqualTo(0.6));
    expect(r.date, DateTime(2026, 12, 3));
    expect(r.merchant, 'BODEGA EL SOL');
  });
}
