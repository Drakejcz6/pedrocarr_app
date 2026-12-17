import 'dart:convert';

/// Datos extraídos del QR del carnet cubano.
class CarnetData {
  final String ci;
  final String? firstName;
  final String? lastName;

  const CarnetData({required this.ci, this.firstName, this.lastName});

  bool get hasName => (firstName != null && firstName!.isNotEmpty) ||
      (lastName != null && lastName!.isNotEmpty);
}

/// Parser pragmático del QR del carnet cubano.
///
/// Acepta y extrae de cualquier texto/URL/JSON:
///  - el número de carnet (11 dígitos consecutivos),
///  - opcionalmente nombres/apellidos cuando el contenido los incluye
///    (JSON con claves `nombre`/`apellido`, segmentos separados por
///    `|` `;` `,` o parámetros de URL).
///
/// El formato oficial del QR puede variar: si hace falta, ajustar
/// únicamente este archivo sin tocar el resto de la app.
class CarnetParser {
  CarnetParser._();

  static final RegExp _ciRegExp = RegExp(r'\d{11}');
  static final RegExp _nameRegExp =
      RegExp(r"^[a-zA-ZÁÉÍÓÚÜÑáéíóúüñ .'\-]{2,}$");

  static CarnetData? parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final text = raw.trim();

    final ciMatch = _ciRegExp.firstMatch(text);
    if (ciMatch == null) return null;
    final ci = ciMatch.group(0)!;

    String? firstName;
    String? lastName;

    // 1) JSON: {"ci":"...","nombre":"...","apellido":"..."}
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) {
        firstName = _clean(decoded, ['nombre', 'nombres', 'firstName', 'name']);
        lastName = _clean(decoded, ['apellido', 'apellidos', 'lastName']);
      }
    } catch (_) {
      // no era JSON: se continúa con las demás estrategias
    }

    // 2) URL con parámetros: ...?ci=91123456789&nombre=Yosvany...
    if (firstName == null && Uri.tryParse(text)?.hasAbsolutePath == true) {
      final uri = Uri.tryParse(text);
      final params = uri?.queryParameters ?? const <String, String>{};
      for (final entry in params.entries) {
        final key = entry.key.toLowerCase();
        if (firstName == null &&
            (key.contains('nom') || key.contains('name') || key == 'n')) {
          if (_nameRegExp.hasMatch(entry.value)) firstName = entry.value.trim();
        }
        if (lastName == null && (key.contains('apel') || key.contains('last'))) {
          if (_nameRegExp.hasMatch(entry.value)) lastName = entry.value.trim();
        }
      }
    }

    // 3) Segmentos delimitados: "Yosvany|Pérez|91123456789|..."
    if (firstName == null) {
      final segments = text
          .split(RegExp(r'[|;,/\n\r]'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      final names = segments.where((s) => _nameRegExp.hasMatch(s)).toList();
      if (names.isNotEmpty) firstName = names.first;
      if (names.length > 1) {
        lastName ??= names[1];
      }
    }

    return CarnetData(ci: ci, firstName: firstName, lastName: lastName);
  }

  static String? _clean(Map<dynamic, dynamic> map, List<String> keys) {
    for (final k in keys) {
      final v = map[k];
      if (v != null && v.toString().trim().isNotEmpty) {
        return v.toString().trim();
      }
    }
    return null;
  }
}
