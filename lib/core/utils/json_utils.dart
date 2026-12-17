/// Utilidades para leer JSON defensivamente: el backend puede devolver
/// los mismos datos con claves ligeramente distintas según el endpoint,
/// así que cada lectura acepta varias claves candidatas.
class JsonUtils {
  JsonUtils._();

  static String str(Map<String, dynamic> j, List<String> keys,
      [String def = '']) {
    for (final k in keys) {
      final v = j[k];
      if (v != null && v.toString().isNotEmpty) return v.toString();
    }
    return def;
  }

  static int integer(Map<String, dynamic> j, List<String> keys, [int def = 0]) {
    for (final k in keys) {
      final v = j[k];
      if (v == null) continue;
      if (v is int) return v;
      if (v is num) return v.toInt();
      final parsed = int.tryParse(v.toString());
      if (parsed != null) return parsed;
    }
    return def;
  }

  static double real(Map<String, dynamic> j, List<String> keys,
      [double def = 0]) {
    for (final k in keys) {
      final v = j[k];
      if (v == null) continue;
      if (v is num) return v.toDouble();
      final parsed = double.tryParse(v.toString());
      if (parsed != null) return parsed;
    }
    return def;
  }

  static bool boolean(Map<String, dynamic> j, List<String> keys,
      [bool def = false]) {
    for (final k in keys) {
      final v = j[k];
      if (v == null) continue;
      if (v is bool) return v;
      if (v is num) return v != 0;
      final s = v.toString().toLowerCase();
      if (s == 'true' || s == '1' || s == 'yes') return true;
      if (s == 'false' || s == '0' || s == 'no') return false;
    }
    return def;
  }

  static Map<String, dynamic> map(Map<String, dynamic> j, List<String> keys) {
    for (final k in keys) {
      final v = j[k];
      if (v is Map) return Map<String, dynamic>.from(v);
    }
    return {};
  }

  static List<Map<String, dynamic>> listMap(
      Map<String, dynamic> j, List<String> keys) {
    for (final k in keys) {
      final v = j[k];
      if (v is List) {
        return v
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList(growable: false);
      }
    }
    return [];
  }

  /// Recorre una ruta anidada, p. ej. `pick(j, ['origin', 'name'])`.
  static dynamic pick(Map<String, dynamic> j, List<String> path) {
    dynamic current = j;
    for (final key in path) {
      if (current is Map) {
        current = current[key];
      } else {
        return null;
      }
    }
    return current;
  }

  /// Lee un string en una ruta anidada con claves candidatas en la hoja.
  static String pickStr(
      Map<String, dynamic> j, List<String> path, List<String> keys) {
    final nested = pick(j, path);
    if (nested is Map) {
      final m = Map<String, dynamic>.from(nested);
      for (final k in keys) {
        final v = m[k];
        if (v != null && v.toString().isNotEmpty) return v.toString();
      }
    }
    return '';
  }

  /// Lee un texto localizado del backend, que llega como
  /// `"texto"` (plain) o `{"es": "...", "en": null}` (i18n del SaaS).
  ///
  /// Prioriza `es`, luego `en`, luego cualquier valor no nulo del mapa.
  static String localized(Map<String, dynamic> j, List<String> keys,
      [String def = '']) {
    for (final k in keys) {
      final v = j[k];
      if (v == null) continue;
      if (v is Map) {
        final m = Map<String, dynamic>.from(v);
        final es = m['es']?.toString();
        if (es != null && es.isNotEmpty) return es;
        final en = m['en']?.toString();
        if (en != null && en.isNotEmpty) return en;
        for (final value in m.values) {
          final s = value?.toString();
          if (s != null && s.isNotEmpty) return s;
        }
      } else {
        final s = v.toString();
        if (s.isNotEmpty) return s;
      }
    }
    return def;
  }

  static DateTime? date(Map<String, dynamic> j, List<String> keys) {
    for (final k in keys) {
      final v = j[k];
      if (v == null) continue;
      final parsed = parseDate(v.toString());
      if (parsed != null) return parsed;
    }
    return null;
  }

  static DateTime? parseDate(String raw) {
    final v = raw.trim();
    if (v.isEmpty) return null;
    final iso = DateTime.tryParse(v);
    if (iso != null) return iso;

    // yyyy-MM-dd HH:mm[:ss]
    final space = RegExp(
            r'^(\d{4})-(\d{1,2})-(\d{1,2})[ T](\d{1,2}):(\d{1,2})(?::(\d{1,2}))?$')
        .firstMatch(v);
    if (space != null) {
      return DateTime(
        int.parse(space.group(1)!),
        int.parse(space.group(2)!),
        int.parse(space.group(3)!),
        int.parse(space.group(4)!),
        int.parse(space.group(5)!),
        space.group(6) != null ? int.parse(space.group(6)!) : 0,
      );
    }

    // dd/MM/yyyy
    final slash = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(v);
    if (slash != null) {
      return DateTime(
        int.parse(slash.group(3)!),
        int.parse(slash.group(2)!),
        int.parse(slash.group(1)!),
      );
    }

    // yyyy-MM-dd (DateTime.tryParse ya lo cubre, se deja por claridad)
    final dash = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(v);
    if (dash != null) {
      return DateTime(
        int.parse(dash.group(1)!),
        int.parse(dash.group(2)!),
        int.parse(dash.group(3)!),
      );
    }
    return null;
  }
}
