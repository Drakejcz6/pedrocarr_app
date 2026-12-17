import 'package:intl/intl.dart';

/// Formateo de montos según la moneda seleccionada (CUP / EUR / USD).
class CurrencyFormatter {
  CurrencyFormatter._();

  static final NumberFormat _number = NumberFormat('#,##0.00', 'es');

  static const Map<String, String> _suffix = {
    'CUP': ' CUP',
    'EUR': ' €',
    'USD': ' USD',
  };

  /// Ej.: `25,00 CUP`, `30,50 €`, `28,00 USD`.
  static String format(double amount, String currency) {
    final code = currency.toUpperCase();
    final suffix = _suffix[code] ?? ' $code';
    return '${_number.format(amount)}$suffix';
  }

  /// Formato compacto de las tarjetas de destino:
  /// `14 500 CUP` (sin decimales, miles con espacio fino).
  static String formatCompact(double amount, String currency) {
    final code = currency.toUpperCase();
    final suffix = _suffix[code] ?? ' $code';
    final rounded = amount.round();
    final digits = rounded.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      buffer.write(digits[i]);
      final remaining = digits.length - 1 - i;
      if (remaining > 0 && remaining % 3 == 0) {
        buffer.write(' '); // espacio de miles (14 500 CUP)
      }
    }
    final sign = rounded < 0 ? '-' : '';
    return '$sign$buffer$suffix';
  }

  /// Sufijo asociado a la moneda.
  static String suffix(String currency) {
    final code = currency.toUpperCase();
    return _suffix[code] ?? ' $code';
  }
}
