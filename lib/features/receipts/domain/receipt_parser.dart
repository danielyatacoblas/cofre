// Parser por reglas para texto OCR de recibos (Perú y latam).
//
// Dart puro: sin dependencias de Flutter. Extrae total, fecha y comercio
// con una confianza 0..1 para cada campo.

/// Resultado del parseo de un recibo.
class ParsedReceipt {
  const ParsedReceipt({
    this.totalCents,
    this.date,
    this.merchant,
    this.totalConfidence = 0,
    this.dateConfidence = 0,
    this.merchantConfidence = 0,
  });

  /// Monto total en céntimos.
  final int? totalCents;

  /// Solo fecha (hora 00:00, local).
  final DateTime? date;

  /// Nombre del comercio.
  final String? merchant;

  final double totalConfidence;
  final double dateConfidence;
  final double merchantConfidence;

  @override
  String toString() =>
      'ParsedReceipt(totalCents: $totalCents, date: $date, '
      'merchant: $merchant, confidence: $totalConfidence/'
      '$dateConfidence/$merchantConfidence)';
}

/// Parser por reglas de recibos OCR en español.
class ReceiptParser {
  const ReceiptParser();

  ParsedReceipt parse(String ocrText, {DateTime? now}) {
    final lines = ocrText
        .split(RegExp(r'\r\n|\r|\n'))
        .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final total = _findTotal(lines);
    final date = _findDate(lines, now ?? DateTime.now());
    final merchant = _findMerchant(lines);
    return ParsedReceipt(
      totalCents: total?.value,
      date: date?.value,
      merchant: merchant?.value,
      totalConfidence: total?.confidence ?? 0,
      dateConfidence: date?.confidence ?? 0,
      merchantConfidence: merchant?.confidence ?? 0,
    );
  }
}

class _Scored<T> {
  const _Scored(this.value, this.confidence);
  final T value;
  final double confidence;
}

class _Amount {
  const _Amount(this.cents, {required this.negative, required this.decimals});
  final int cents;
  final bool negative;
  final bool decimals;
}

// ---------------------------------------------------------------------------
// Normalización
// ---------------------------------------------------------------------------

const _accents = {
  'Á': 'A',
  'É': 'E',
  'Í': 'I',
  'Ó': 'O',
  'Ú': 'U',
  'Ü': 'U',
  'À': 'A',
  'È': 'E',
  'Ì': 'I',
  'Ò': 'O',
  'Ù': 'U',
};

/// Mayúsculas sin tildes; conserva la longitud de la línea.
String _upper(String s) {
  var u = s.toUpperCase();
  _accents.forEach((k, v) => u = u.replaceAll(k, v));
  return u;
}

final _zeroInWord = RegExp(r'(?<=[A-Z])0|0(?=[A-Z])');

/// Clave para detectar etiquetas: corrige "T0TAL" (cero por O).
String _labelKey(String line) => _upper(line).replaceAll(_zeroInWord, 'O');

int _letterCount(String upper) => RegExp(r'[A-ZÑ]').allMatches(upper).length;

// ---------------------------------------------------------------------------
// Montos
// ---------------------------------------------------------------------------

final _timeRe = RegExp(r'\d{1,2}:\d{2}(?::\d{2})?');
final _dateLikeRe = RegExp(r'\d{1,4} ?[/.\-] ?\d{1,2} ?[/.\-] ?\d{2,4}');
final _percentRe = RegExp(r'\d+(?:[.,]\d+)? ?%');
final _longDigitsRe = RegExp(r'\d{7,}');
final _serialRe = RegExp(r'(?<![\d.,])[A-Z]{0,2}\d{2,4} ?- ?\d{3,}');
final _oAfterDigitRe = RegExp(r'(?<=\d[.,]?)O(?![A-Z])');
final _oBeforeDigitRe = RegExp(r'(?<![A-Z])O(?=[.,]?\d)');
final _spaceBeforeSepRe = RegExp(r'(\d) ([.,]) ?(\d{1,2})(?!\d)');
final _spaceAfterSepRe = RegExp(r'(\d)([.,]) (\d{2})(?!\d)');
final _currencyRe = RegExp(r'S/\.?|US\$|USD|PEN|\$');
final _amountRe = RegExp(
  r'(?:(-) ?)?(?:(?:S/|US\$|USD|PEN|\$) )?(?:(-) ?)?(?<![\d.,A-Z])'
  r'(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2})?|\d+(?:[.,]\d{1,2})?)'
  r'(?![\dA-Z])',
);

List<_Amount> _amounts(String line) {
  var s = _upper(line)
      .replaceAll(_timeRe, ' ')
      .replaceAll(_dateLikeRe, ' ')
      .replaceAll(_percentRe, ' ')
      .replaceAll(_longDigitsRe, ' ')
      .replaceAll(_serialRe, ' ')
      .replaceAll(_oAfterDigitRe, '0')
      .replaceAll(_oBeforeDigitRe, '0');
  s = s
      .replaceAllMapped(_spaceBeforeSepRe, (m) => '${m[1]}${m[2]}${m[3]}')
      .replaceAllMapped(_spaceAfterSepRe, (m) => '${m[1]}${m[2]}${m[3]}')
      .replaceAllMapped(_currencyRe, (m) {
        final c = m[0]!.startsWith('S/') ? 'S/' : m[0]!;
        return ' $c ';
      })
      .replaceAll(RegExp(r'\s+'), ' ');
  final out = <_Amount>[];
  for (final m in _amountRe.allMatches(s)) {
    final raw = m[3]!;
    final cents = _toCents(raw);
    if (cents == null) continue;
    out.add(
      _Amount(
        cents,
        negative: m[1] != null || m[2] != null,
        decimals: RegExp(r'[.,]\d{1,2}$').hasMatch(raw),
      ),
    );
  }
  return out;
}

int? _toCents(String raw) {
  final sep = raw.lastIndexOf(RegExp(r'[.,]'));
  if (sep < 0) return int.tryParse(raw).let((v) => v * 100);
  final frac = raw.substring(sep + 1);
  final intDigits = raw.substring(0, sep).replaceAll(RegExp(r'[.,]'), '');
  if (frac.length <= 2) {
    final whole = int.tryParse(intDigits.isEmpty ? '0' : intDigits);
    final dec = int.tryParse(frac.padRight(2, '0'));
    if (whole == null || dec == null) return null;
    return whole * 100 + dec;
  }
  // Tres dígitos tras el último separador: separador de miles.
  return int.tryParse(raw.replaceAll(RegExp(r'[.,]'), '')).let((v) => v * 100);
}

extension on int? {
  int? let(int Function(int) f) => this == null ? null : f(this!);
}

/// Último monto positivo de la línea; prefiere los que tienen decimales.
int? _lastPositiveAmount(String line) {
  final all = _amounts(line).where((a) => !a.negative && a.cents > 0).toList();
  if (all.isEmpty) return null;
  final withDecimals = all.where((a) => a.decimals).toList();
  return (withDecimals.isNotEmpty ? withDecimals.last : all.last).cents;
}

// ---------------------------------------------------------------------------
// Total
// ---------------------------------------------------------------------------

final _totalWordRe = RegExp(r'(?<![A-Z])T ?O ?T ?A ?L(?![A-Z])');
final _netoRe = RegExp(r'(?<![A-Z])NETO A PAGAR');
final _strongTotalRe = RegExp(
  r'IMPORTE ?TOTAL|MONTO ?TOTAL|TOTAL ?A ?PAGAR|'
  r'TOTAL ?(?:S/|PEN|USD|US\$|\$|SOLES|VENTA)',
);
final _inclTaxRe = RegExp(
  r'INC(?:L(?:UIDO|UYE)?)?\.? ?(?:EL )?(?:IGV|I\.G\.V\.?|IVA)',
);
final _notTotalRe = RegExp(
  r'(?<![A-Z])(?:SUB ?[-.]? ?T ?O ?T ?A ?L|OP\. ?GRAVADA|GRAVAD[AO]S?|'
  r'EXONERAD[AO]S?|INAFECT[AO]S?|IGV|I\.G\.V|IVA|DESCUENTOS?|DSCTO|DCTO|'
  r'VUELTO|CAMBIO|EFECTIVO|RECIBIDO|PROPINA|ITEMS?|ARTICULOS|PRODUCTOS|'
  r'UNIDADES|CANT(?:IDAD)?)(?![A-Z])',
);
final _currencyOnlyRe = RegExp(r'S/\.?|US\$|USD|PEN|SOLES');

bool _excluded(String key) =>
    _notTotalRe.hasMatch(key.replaceAll(_inclTaxRe, ' '));

_Scored<int>? _findTotal(List<String> lines) {
  int? bestCents;
  var bestPriority = 0;
  var bestConf = 0.0;
  for (var i = 0; i < lines.length; i++) {
    final key = _labelKey(lines[i]);
    final neto = _netoRe.hasMatch(key);
    if (!neto && !_totalWordRe.hasMatch(key)) continue;
    if (_excluded(key)) continue;
    final strong = neto || _strongTotalRe.hasMatch(key);
    final ocrFixed = !neto && !_upper(lines[i]).contains('TOTAL');

    var cents = _lastPositiveAmount(lines[i]);
    var sameLine = true;
    if (cents == null) {
      sameLine = false;
      // Total en la línea siguiente (o tras una línea con solo "S/").
      for (var j = i + 1; j < lines.length && j <= i + 2; j++) {
        final nextKey = _labelKey(lines[j]);
        if (_excluded(nextKey)) break;
        cents = _lastPositiveAmount(lines[j]);
        if (cents != null) break;
        if (_letterCount(nextKey.replaceAll(_currencyOnlyRe, '')) > 0) break;
      }
    }
    if (cents == null) continue;

    final priority = strong ? 2 : 1;
    if (priority >= bestPriority) {
      bestPriority = priority;
      bestCents = cents;
      bestConf =
          (strong ? 0.95 : 0.9) - (sameLine ? 0 : 0.05) - (ocrFixed ? 0.05 : 0);
    }
  }
  if (bestCents != null) return _Scored(bestCents, bestConf);
  return _columnTotal(lines) ?? _fallbackTotal(lines);
}

final _pureAmountRe = RegExp(
  r'^\s*(S/\.?|\$|PEN|USD)?\s*\d{1,6}([.,]\d{2})\s*$',
);

/// Real OCR often returns two columns: all labels first, then all amounts,
/// so "TOTAL S/" has no number next to it. Recover the total with
/// arithmetic checks over the amount column:
/// - cash - total = change (EFECTIVO / VUELTO),
/// - total = sum of a run of item prices,
/// - total ≈ taxable base + tax.
_Scored<int>? _columnTotal(List<String> lines) {
  final amounts = <int>[];
  for (final line in lines) {
    if (!_pureAmountRe.hasMatch(_upper(line))) continue;
    final a = _amounts(line).where((x) => x.decimals && !x.negative);
    if (a.isNotEmpty && a.last.cents > 0) amounts.add(a.last.cents);
  }
  if (amounts.length < 3) return null;
  var best = -1;
  var bestScore = 0;
  for (var i = 0; i < amounts.length; i++) {
    final t = amounts[i];
    var score = 0;
    // cash - total = change
    for (var p = 0; p < amounts.length && score < 2; p++) {
      if (amounts[p] <= t) continue;
      if (amounts.contains(amounts[p] - t)) score += 2;
    }
    // sum of a contiguous run of earlier amounts (at least two)
    var run = false;
    for (var start = 0; start < i && !run; start++) {
      var sum = 0;
      for (var k = start; k < i; k++) {
        sum += amounts[k];
        if (k > start && sum == t) {
          run = true;
          break;
        }
        if (sum > t) break;
      }
    }
    if (run) score += 2;
    // base + tax within 10 cents
    for (var x = 0; x < i && score < 5; x++) {
      for (var y = 0; y < i; y++) {
        if (x != y &&
            amounts[x] > amounts[y] &&
            (amounts[x] + amounts[y] - t).abs() <= 10) {
          score += 1;
          break;
        }
      }
    }
    if (score > bestScore || (score == bestScore && score > 0 && t > best)) {
      bestScore = score;
      best = t;
    }
  }
  if (bestScore < 2) return null;
  return _Scored(best, bestScore >= 4 ? 0.75 : 0.62);
}

/// Sin etiqueta TOTAL: el monto mayor cerca del final, con confianza baja.
_Scored<int>? _fallbackTotal(List<String> lines) {
  int? best;
  final start = (lines.length * 0.4).floor();
  for (var i = start; i < lines.length; i++) {
    if (_excluded(_labelKey(lines[i]))) continue;
    for (final a in _amounts(lines[i])) {
      if (a.negative || !a.decimals || a.cents <= 0) continue;
      if (best == null || a.cents > best) best = a.cents;
    }
  }
  return best == null ? null : _Scored(best, 0.35);
}

// ---------------------------------------------------------------------------
// Fecha
// ---------------------------------------------------------------------------

final _ymdRe = RegExp(
  r'(?<!\d)(\d{4}) ?[-/.] ?(\d{1,2}) ?[-/.] ?(\d{1,2})(?![\d]|[.,]\d)',
);
final _dmyRe = RegExp(
  r'(?<![\d.,])(\d{1,2}) ?[-/.] ?(\d{1,2}) ?[-/.] ?(\d{4}|\d{2})(?![\d]|[.,]\d)',
);
final _namedRe = RegExp(
  r'(?<!\d)(\d{1,2}) ?(?:DE |[-/.] ?)?'
  r'(ENERO|FEBRERO|MARZO|ABRIL|MAYO|JUNIO|JULIO|AGOSTO|SEPTIEMBRE|'
  r'SETIEMBRE|OCTUBRE|NOVIEMBRE|DICIEMBRE|ENE|FEB|MAR|ABR|MAY|JUN|JUL|AGO|'
  r'SEPT|SEP|SET|OCT|NOV|DIC)(?![A-Z])\.? ?(?:DEL? |[-/.] ?)?'
  r'(\d{4}|\d{2})(?![\d]|[.,]\d)',
);
const _months = {
  'ENE': 1,
  'FEB': 2,
  'MAR': 3,
  'ABR': 4,
  'MAY': 5,
  'JUN': 6,
  'JUL': 7,
  'AGO': 8,
  'SEP': 9,
  'SET': 9,
  'OCT': 10,
  'NOV': 11,
  'DIC': 12,
};
final _dateLabelRe = RegExp(r'FECHA|EMISION|F\. ?EMIS');
final _dueLabelRe = RegExp(r'VENC');

int _year(String y) => y.length == 2 ? 2000 + int.parse(y) : int.parse(y);

DateTime? _validDate(int y, int m, int d, DateTime now) {
  if (y < 2000 || m < 1 || m > 12 || d < 1 || d > 31) return null;
  final dt = DateTime(y, m, d);
  if (dt.year != y || dt.month != m || dt.day != d) return null;
  if (dt.isAfter(DateTime(now.year, now.month, now.day + 1))) return null;
  return dt;
}

/// Fechas de una línea con su confianza base.
List<_Scored<DateTime>> _datesIn(String line, DateTime now) {
  final out = <_Scored<DateTime>>[];
  var u = _upper(line);
  for (final m in _ymdRe.allMatches(u)) {
    final dt = _validDate(
      int.parse(m[1]!),
      int.parse(m[2]!),
      int.parse(m[3]!),
      now,
    );
    if (dt != null) out.add(_Scored(dt, 0.85));
  }
  u = u.replaceAll(_ymdRe, ' ');
  for (final m in _dmyRe.allMatches(u)) {
    final dt = _validDate(
      _year(m[3]!),
      int.parse(m[2]!),
      int.parse(m[1]!),
      now,
    );
    if (dt != null) out.add(_Scored(dt, m[3]!.length == 4 ? 0.85 : 0.75));
  }
  for (final m in _namedRe.allMatches(u)) {
    final month = _months[m[2]!.substring(0, 3)];
    if (month == null) continue;
    final dt = _validDate(_year(m[3]!), month, int.parse(m[1]!), now);
    if (dt != null) out.add(_Scored(dt, m[3]!.length == 4 ? 0.85 : 0.75));
  }
  return out;
}

_Scored<DateTime>? _findDate(List<String> lines, DateTime now) {
  _Scored<DateTime>? best;
  for (final line in lines) {
    final u = _upper(line);
    final labeled = _dateLabelRe.hasMatch(u);
    final due = _dueLabelRe.hasMatch(u);
    for (final c in _datesIn(line, now)) {
      var conf = c.confidence;
      if (labeled) conf += 0.1;
      if (due) conf -= 0.3;
      conf = conf.clamp(0.0, 0.98);
      if (best == null || conf > best.confidence) best = _Scored(c.value, conf);
    }
  }
  return best;
}

// ---------------------------------------------------------------------------
// Comercio
// ---------------------------------------------------------------------------

const _headerLines = 8;
final _rucRe = RegExp(
  r'(?<![A-Z])(?:R ?\.? ?U ?\.? ?C|NIT|CUIT|RFC|RUT)(?![A-Z])',
);
final _addressRe = RegExp(
  r'^(?:AV|AVDA|AVENIDA|JR|JIRON|CALLE|CAL|CAR|CARR|CARRETERA|CARRERA|PSJE|'
  r'PASAJE|PJE|MZ|MZA|URB|PROL|LT|LOTE|KM|DIRECCION|DIR)(?![A-Z])|'
  r' (?:AV|JR|CAL)\. ',
);
final _phoneRe = RegExp(
  r'(?<![A-Z])(?:TEL[A-Z]*|TLF|CEL[A-Z]*|FONO|WHATSAPP|WSP)(?![A-Z])|'
  r'\d{3}[ -]?\d{3}[ -]?\d{3}',
);
final _docRe = RegExp(
  r'BOLETA|FACTURA|TICKET|NOTA DE (?:VENTA|CREDITO)|ELECTRONICA|COMPROBANTE|'
  r'RECIBO|SERIE',
);
final _serialHeaderRe = RegExp(r'(?<![A-Z0-9])[A-Z0-9]{3,4} ?- ?\d{3,}');
final _noiseHeaderRe = RegExp(
  r'BIENVENID|GRACIAS|CLIENTE|CAJER|(?<![A-Z])CAJA(?![A-Z])|MOZO|'
  r'(?<![A-Z])MESA(?![A-Z])|(?<![A-Z])DNI(?![A-Z])|VENDEDOR|ATENDID|SUCURSAL|'
  r'(?<![A-Z])PERU$',
);
final _legalSuffixRe = RegExp(
  r'(?<![A-Z])(?:S\.?A\.?C\.?|S\.A\.?|E\.?I\.?R\.?L\.?|S\.?R\.?L\.?)$',
);

_Scored<String>? _findMerchant(List<String> lines) {
  for (var i = 0; i < lines.length && i < _headerLines; i++) {
    final line = lines[i];
    final u = _upper(line);
    // El encabezado termina en la primera fecha, hora o monto.
    if (_timeRe.hasMatch(u) ||
        _ymdRe.hasMatch(u) ||
        _dmyRe.hasMatch(u) ||
        _namedRe.hasMatch(u) ||
        _amounts(line).any((a) => a.decimals)) {
      break;
    }
    if (_rucRe.hasMatch(u) ||
        _addressRe.hasMatch(u) ||
        _phoneRe.hasMatch(u) ||
        _docRe.hasMatch(u) ||
        _serialHeaderRe.hasMatch(u) ||
        _noiseHeaderRe.hasMatch(u)) {
      continue;
    }
    final letters = _letterCount(u);
    final nonSpace = u.replaceAll(' ', '').length;
    if (letters < 3 || letters / nonSpace < 0.6) continue;

    final name = line
        .replaceAll(RegExp(r'(?<=[A-Za-zÑñ])0(?=[A-Za-zÑñ])'), 'O')
        .replaceAll(RegExp(r'^[\s*=\-_#~|:]+|[\s*=\-_#~|:]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) continue;
    var conf = i == 0 ? 0.85 : (i <= 2 ? 0.75 : 0.6);
    if (_legalSuffixRe.hasMatch(_upper(name))) conf += 0.1;
    return _Scored(name, conf.clamp(0.0, 0.95));
  }
  return null;
}
