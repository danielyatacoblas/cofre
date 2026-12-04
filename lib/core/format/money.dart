import 'package:intl/intl.dart';

String currencySymbol(String currency) => switch (currency) {
  'PEN' => 'S/',
  'USD' => r'US$',
  'EUR' => '€',
  _ => currency,
};

/// 123456 → "S/ 1,234.56". Negative values keep a leading minus sign.
String formatMoney(int cents, {String currency = 'PEN', bool signed = false}) {
  final f = NumberFormat('#,##0.00', 'en_US');
  final abs = f.format(cents.abs() / 100);
  final sign = cents < 0 ? '-' : (signed && cents > 0 ? '+' : '');
  return '$sign${currencySymbol(currency)} $abs';
}

/// Natural Spanish reading for screen readers: 323366 → "3233 soles con
/// 66 céntimos". Digits stay grouped so TalkBack reads a whole number.
String spokenMoney(int cents, {String currency = 'PEN', bool signed = false}) {
  final abs = cents.abs();
  final whole = abs ~/ 100;
  final frac = abs % 100;
  final (one, many, sub) = switch (currency) {
    'PEN' => ('sol', 'soles', 'céntimos'),
    'USD' => ('dólar', 'dólares', 'centavos'),
    'EUR' => ('euro', 'euros', 'céntimos'),
    _ => (currency, currency, 'céntimos'),
  };
  final sign = cents < 0 ? 'menos ' : (signed && cents > 0 ? 'más ' : '');
  final unit = whole == 1 ? one : many;
  final base = '$sign$whole $unit';
  if (frac == 0) return base;
  return '$base con $frac ${frac == 1 ? sub.substring(0, sub.length - 1) : sub}';
}

/// Parses user input such as "12", "12.5", "12,50" or "1,234.50" into cents.
/// Returns null for empty, invalid or non-positive amounts.
int? parseMoneyInput(String input) {
  var s = input.trim().replaceAll(RegExp(r'[^0-9.,]'), '');
  if (s.isEmpty) return null;
  final lastDot = s.lastIndexOf('.');
  final lastComma = s.lastIndexOf(',');
  final decimalAt = lastDot > lastComma ? lastDot : lastComma;
  String whole;
  var frac = '';
  if (decimalAt >= 0 && s.length - decimalAt - 1 <= 2) {
    whole = s.substring(0, decimalAt);
    frac = s.substring(decimalAt + 1);
  } else {
    whole = s;
  }
  whole = whole.replaceAll(RegExp(r'[.,]'), '');
  if (whole.isEmpty) whole = '0';
  s = '$whole${frac.padRight(2, '0')}';
  final cents = int.tryParse(s);
  if (cents == null || cents <= 0) return null;
  return cents;
}

String formatMonth(DateTime month) {
  final s = DateFormat('MMMM yyyy', 'es').format(month);
  return s[0].toUpperCase() + s.substring(1);
}

String formatDay(DateTime d) => DateFormat('EEE d MMM', 'es').format(d);
