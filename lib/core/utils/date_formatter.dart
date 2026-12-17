import 'package:intl/intl.dart';

/// Formateo y utilidades de fechas.
///
/// Todos los métodos aceptan un idioma (`es` por defecto) que debe
/// haberse inicializado con `initializeDateFormatting` en el main.
class DateFormatter {
  DateFormatter._();

  /// `sábado 14 de diciembre de 2026`
  static String fullDate(DateTime d, {String locale = 'es'}) =>
      DateFormat("EEEE d 'de' MMMM 'de' y", locale).format(d);

  /// `14 dic 2026`
  static String shortDate(DateTime d, {String locale = 'es'}) =>
      DateFormat('d MMM y', locale).format(d);

  /// `sábado`
  static String weekday(DateTime d, {String locale = 'es'}) =>
      DateFormat('EEEE', locale).format(d);

  /// `14 de diciembre`
  static String dayMonth(DateTime d, {String locale = 'es'}) =>
      DateFormat("d 'de' MMMM", locale).format(d);

  /// `14 dic`
  static String shortDayMonth(DateTime d, {String locale = 'es'}) =>
      DateFormat('d MMM', locale).format(d);

  /// `08:30`
  static String time(DateTime d, {String locale = 'es'}) =>
      DateFormat('HH:mm', locale).format(d);

  /// `14 dic 2026, 08:30`
  static String dateTime(DateTime d, {String locale = 'es'}) =>
      DateFormat('d MMM y, HH:mm', locale).format(d);

  /// Convierte fechas de la API (ISO, `yyyy-MM-dd HH:mm`, `dd/MM/yyyy`).
  static DateTime? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw.trim()) ??
        DateFormat('dd/MM/yyyy').tryParse(raw.trim()) ??
        DateFormat('yyyy-MM-dd').tryParse(raw.trim());
  }

  /// Fecha API con fallback visible.
  static String fromApi(String? raw, {String fallback = '—', String locale = 'es'}) {
    final parsed = tryParse(raw);
    return parsed != null ? shortDate(parsed, locale: locale) : fallback;
  }

  /// Días que faltan hasta la fecha (negativo si ya pasó).
  static int daysUntil(DateTime date) {
    final now = DateTime.now();
    final a = DateTime(date.year, date.month, date.day);
    final b = DateTime(now.year, now.month, now.day);
    return a.difference(b).inDays;
  }

  /// Texto relativo: `Hoy`, `Mañana`, `En 3 días`, `Hace 2 días`.
  static String relative(DateTime date, {String locale = 'es'}) {
    final days = daysUntil(date);
    switch (days) {
      case 0:
        return 'Hoy';
      case 1:
        return 'Mañana';
      case 2:
        return 'Pasado mañana';
      default:
        return days > 0 ? 'En $days días' : 'Hace ${-days} días';
    }
  }

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Fecha de salida combinada con hora textual (`08:30`).
  static DateTime combineWithTime(DateTime date, String? time) {
    if (time == null || !time.contains(':')) return date;
    final parts = time.split(':');
    final hour = int.tryParse(parts[0]) ?? 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return DateTime(date.year, date.month, date.day, hour, minute);
  }
}
