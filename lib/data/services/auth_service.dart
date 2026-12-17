import 'dart:convert';

import 'package:dio/dio.dart';

import '../../core/config/api_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/dio_client.dart';
import '../../core/storage/session_manager.dart';
import '../../core/utils/json_utils.dart';
import '../models/auth_response_model.dart';
import '../models/user_model.dart';

/// Autenticación: login (GET con Basic auth), registro, recuperación y
/// perfil.
///
/// ── Endpoints VERIFICADOS EN VIVO y en el bundle oficial (2026-12-15) ──
///  - Login: `GET /auth/login` con `Authorization: Basic base64(email:password)`
///    (el `POST /auth/login` responde 404: ruta fantasma). La respuesta es
///    `{data: {profile, Authorization}}` (la web oficial hace
///    `profile.token = data.Authorization`).
///  - Registro: `POST /auth/sign-up` — la web oficial envía
///    `{name, lastName, email, username (=email), password, clientType: "Web",
///    clientVersion: "2", url}`; el validador exige `.name`, `.lastName`,
///    `.username`. Tras registrarse, la web pide activar la cuenta por correo
///    (`auth/validate` con `type` de activación / `auth/send` para reenviar).
///  - Recuperar contraseña (flujo oficial de 3 pasos):
///    - Paso 1: `GET /auth/forgot?email=...` → envía un código PIN al correo
///      (404 = "Usuario no encontrado").
///    - Paso 2: `POST /auth/validate` con `{pin, value: email, type: "forgot"}`
///      → responde `{data: {profile, Authorization}}` (el usuario queda
///      LOGUEADO, igual que en la web oficial).
///    - Paso 2b (reenviar código): `POST /auth/send` con
///      `{value: email, type: "forgot"}`.
///    - Paso 3: `PATCH /auth/profile` con `{password}` usando el token del
///      paso 2 (es el `updatePassword` del `LoggedInUserService` de la web).
///  - Perfil: `GET /profile` (verificado: 401 sin token; `POST /auth/me`
///    responde 404: ruta fantasma).
class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  Dio get _dio => DioClient.dio;

  /// Login: `GET /auth/login` con header `Authorization: Basic base64(email:password)`.
  Future<AuthResponseModel> login(String email, String password) async {
    final credentials = base64.encode(utf8.encode('$email:$password'));
    final response = await _dio.get(
      ApiConfig.login,
      options: Options(headers: {'Authorization': 'Basic $credentials'}),
    );
    final data = response.data;
    final auth = AuthResponseModel.fromJson(
        data is Map ? Map<String, dynamic>.from(data) : {});
    if (auth.token.isEmpty) {
      throw ApiException.simple(
          'No se recibió el token de sesión. Intenta de nuevo.');
    }
    return auth;
  }

  /// Registro: `POST /auth/sign-up` con el payload del sitio oficial.
  ///
  /// Tras el alta, la cuenta puede requerir activación por correo (la web
  /// redirige a "activate-account"); el backend puede responder con esa
  /// indicación en `errors`.
  Future<void> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    required String phone,
    required String documentNumber,
    required String genre,
  }) async {
    await _dio.post(ApiConfig.register, data: <String, dynamic>{
      // Núcleo del payload oficial (verificado con el validador):
      'name': firstName.trim(),
      'lastName': lastName.trim(),
      'email': email.trim(),
      'username': email.trim(), // la web: username = email
      'password': password,
      'clientType': 'Web',
      'clientVersion': ApiConfig.apiVersion,
      'url': ApiConfig.origin,
      // Datos adicionales que recoge la app (tolerados por el backend):
      'phone': phone.trim(),
      'FirstDocumentTypeId': 1, // 1 = CI
      'FirstDocumentNumber': documentNumber.trim(),
      'genre': genre, // en inglés: female / male
    });
  }

  /// Recuperar contraseña (legacy): `GET /auth/forgot?email=...`
  /// (la web oficial lo llama con GET y query param, no con POST).
  Future<void> forgotPassword(String email) async {
    await _dio.get(
      ApiConfig.forgotPassword,
      queryParameters: <String, dynamic>{'email': email.trim()},
    );
  }

  // ── Recuperar contraseña (flujo oficial de la web) ────────────────

  /// Paso 1: Solicita el código de verificación (PIN) al correo.
  ///
  /// Endpoint: `GET /auth/forgot?email=...` (la web oficial lo llama así:
  /// `passForgot(t)` → GET con `params: {email}`; un 404 significa
  /// "Usuario no encontrado").
  Future<void> requestResetCode(String email) async {
    await _dio.get(
      ApiConfig.forgotPassword,
      queryParameters: <String, dynamic>{'email': email.trim()},
    );
  }

  /// Reenvía el código de verificación al correo.
  ///
  /// Endpoint: `POST /auth/send` con `{value: "<email>", type: "forgot"}`
  /// (es el `reSendPing` del bundle oficial; el validador exige `.value`).
  Future<void> resendResetCode(String email) async {
    await _dio.post(
      ApiConfig.sendPinCode,
      data: <String, dynamic>{
        'value': email.trim(),
        'type': 'forgot',
      },
    );
  }

  /// Paso 2: Valida el PIN; si es correcto el usuario queda AUTENTICADO.
  ///
  /// Endpoint: `POST /auth/validate` con
  /// `{pin, value: "<email>", type: "forgot"}`. La respuesta trae
  /// `{data: {profile, Authorization}}` — la sesión se guarda con
  /// [SessionManager] para que el siguiente paso (`PATCH /auth/profile`)
  /// viaje ya autenticado, igual que en la web oficial.
  ///
  /// Devuelve la sesión resultante (token + usuario) o null si el
  /// backend no devolvió token.
  Future<AuthResponseModel?> validateResetCode(
      String email, String pin) async {
    final response = await _dio.post(
      ApiConfig.validatePinCode,
      data: <String, dynamic>{
        'pin': pin.trim(),
        'value': email.trim(),
        'type': 'forgot',
      },
    );
    final data = response.data;
    if (data is Map) {
      final auth =
          AuthResponseModel.fromJson(Map<String, dynamic>.from(data));
      if (auth.token.isNotEmpty) {
        // Guarda la sesión ANTES del PATCH para que el AuthInterceptor
        // inyecte el token (comportamiento de la web: el usuario queda
        // logueado al validar el código).
        await SessionManager.instance.onLogin(auth);
        return auth;
      }
    }
    return null;
  }

  /// Paso 3: Restablece la contraseña del usuario recién autenticado.
  ///
  /// Endpoint: `PATCH /auth/profile` con `{password}` (el
  /// `updatePassword({password})` del `LoggedInUserService` oficial).
  /// Debe llamarse DESPUÉS de [validateResetCode] (que deja la sesión
  /// activa con el token devuelto por el backend).
  Future<void> updatePassword(String newPassword) async {
    await _dio.patch(
      ApiConfig.updateProfile,
      data: <String, dynamic>{'password': newPassword},
    );
  }

  /// Cerrar sesión en el backend (`GET /auth/logout`) y limpiar el token
  /// local. Best-effort: nunca falla el cierre local por un error de red.
  Future<void> logout() async {
    try {
      await _dio.get(ApiConfig.logout);
    } catch (_) {
      // La sesión local se cierra igualmente en SessionManager.
    }
  }

  /// Perfil actual: `GET /profile` (tolerante si falla).
  ///
  /// La respuesta puede llegar como `{data: {profile}}` (login/validate)
  /// o con el usuario directo en `data`.
  Future<UserModel?> profile() async {
    try {
      final response = await _dio.get(ApiConfig.profile);
      final data = response.data;
      if (data is Map) {
        final root = Map<String, dynamic>.from(data);
        final inner = JsonUtils.map(root, ['data']);
        dynamic candidate = inner.isNotEmpty
            ? (inner['profile'] ?? inner['user'] ?? inner)
            : (root['user'] ?? root['profile'] ?? root);
        if (candidate is Map) {
          return UserModel.fromJson(Map<String, dynamic>.from(candidate));
        }
      }
    } on ConnectionException {
      rethrow;
    } catch (_) {}
    return null;
  }
}
