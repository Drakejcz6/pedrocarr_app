/// Validadores de formularios con mensajes en español.
class Validators {
  Validators._();

  static final RegExp _emailRegExp = RegExp(
    r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$',
  );

  /// Letras (incluye acentuadas/ñ), espacios, puntos, apóstrofos y guiones.
  static final RegExp _nameRegExp =
      RegExp(r"^[a-zA-ZÁÉÍÓÚÜÑáéíóúüñ .'\-]+$");

  static final RegExp _ciRegExp = RegExp(r'^\d{11}$');

  static String? required(String? v, [String label = 'Este campo']) {
    if (v == null || v.trim().isEmpty) return '$label es obligatorio.';
    return null;
  }

  static String? name(String? v, {String label = 'El nombre'}) {
    if (v == null || v.trim().isEmpty) return '$label es obligatorio.';
    final t = v.trim();
    if (t.length < 2) return '$label debe tener al menos 2 caracteres.';
    if (!_nameRegExp.hasMatch(t)) return '$label solo puede contener letras.';
    return null;
  }

  static String? email(String? v) {
    if (v == null || v.trim().isEmpty) return 'El correo es obligatorio.';
    if (!_emailRegExp.hasMatch(v.trim())) return 'Introduce un correo válido.';
    return null;
  }

  static String? password(String? v) {
    if (v == null || v.isEmpty) return 'La contraseña es obligatoria.';
    if (v.length < 6) return 'Mínimo 6 caracteres.';
    return null;
  }

  static String? confirmPassword(String? v, String original) {
    if (v == null || v.isEmpty) return 'Confirma la contraseña.';
    if (v != original) return 'Las contraseñas no coinciden.';
    return null;
  }

  /// Teléfono cubano: 8 dígitos, con o sin prefijo +53.
  static String? cubanPhone(String? v) {
    if (v == null || v.trim().isEmpty) return 'El teléfono es obligatorio.';
    final digits = v.replaceAll(RegExp(r'[\s\-()]'), '').replaceFirst(RegExp(r'^\+?53'), '');
    if (digits.length != 8 || !RegExp(r'^\d{8}$').hasMatch(digits)) {
      return 'Teléfono inválido: 8 dígitos (prefijo +53).';
    }
    return null;
  }

  /// Carné de identidad cubano: exactamente 11 dígitos.
  static String? ci(String? v, {String label = 'El carnet de identidad'}) {
    if (v == null || v.trim().isEmpty) return '$label es obligatorio.';
    final digits = v.trim();
    if (!_ciRegExp.hasMatch(digits)) return '$label debe tener 11 dígitos.';
    return null;
  }

  static String? numeric(String? v, String label) {
    if (v == null || v.trim().isEmpty) return '$label es obligatorio.';
    if (int.tryParse(v.trim()) == null) return '$label debe ser numérico.';
    return null;
  }

  static String? minLength(String? v, int min, String label) {
    if (v == null || v.trim().isEmpty) return '$label es obligatorio.';
    if (v.trim().length < min) return '$label debe tener al menos $min caracteres.';
    return null;
  }
}
