import '../services/auth_service.dart';
import '../models/auth_response_model.dart';
import '../models/user_model.dart';

/// Repositorio de autenticación (sin caché offline: requiere conexión).
class AuthRepository {
  AuthRepository._();

  static final AuthRepository instance = AuthRepository._();

  AuthService get _service => AuthService.instance;

  Future<AuthResponseModel> login(String email, String password) =>
      _service.login(email, password);

  Future<void> register({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String documentNumber,
    required String genre,
    required String password,
  }) =>
      _service.register(
        firstName: firstName,
        lastName: lastName,
        email: email,
        phone: phone,
        documentNumber: documentNumber,
        genre: genre,
        password: password,
      );

  /// Método legacy para compatibilidad.
  Future<void> forgotPassword(String email) => _service.forgotPassword(email);

  Future<UserModel?> profile() => _service.profile();

  // ── Flujo oficial de recuperación (web de PEDROCARR) ───────────────

  /// Paso 1: Solicita el código de verificación (PIN) al correo
  /// (`GET /auth/forgot?email=...`).
  Future<void> requestResetCode(String email) =>
      _service.requestResetCode(email);

  /// Paso 1b: Reenvía el código de verificación (`POST /auth/send`).
  Future<void> resendResetCode(String email) =>
      _service.resendResetCode(email);

  /// Paso 2: Valida el PIN (`POST /auth/validate`). Si es correcto, el
  /// usuario queda autenticado (la sesión se guarda) y se devuelve para
  /// que la UI lo refleje.
  Future<AuthResponseModel?> validateResetCode(String email, String pin) =>
      _service.validateResetCode(email, pin);

  /// Paso 3: Restablece la contraseña (`PATCH /auth/profile` con
  /// `{password}`); requiere la sesión creada en el paso 2.
  Future<void> updatePassword(String newPassword) =>
      _service.updatePassword(newPassword);
}
