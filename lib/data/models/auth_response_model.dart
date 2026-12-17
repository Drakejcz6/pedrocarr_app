import '../../core/utils/json_utils.dart';
import 'user_model.dart';

/// Respuesta del login / validación de PIN de PEDROCARR.
///
/// Formato REAL de la API (extraído del bundle oficial de
/// www.pedrocarr.com y verificado en vivo):
///
/// ```json
/// {
///   "meta": {...},
///   "data": {
///     "profile": { "id": ..., "name": "...", "lastName": "...", ... },
///     "Authorization": "<token de sesión>"
///   }
/// }
/// ```
///
/// La web oficial hace exactamente:
/// `profile = resp.data.profile; profile.token = resp.data.Authorization;`
class AuthResponseModel {
  final String token;
  final UserModel? user;

  const AuthResponseModel({required this.token, this.user});

  factory AuthResponseModel.fromJson(Map<String, dynamic> j) {
    final data = JsonUtils.map(j, ['data']);

    // ── Token de sesión ────────────────────────────────────────────────
    // Ubicación oficial: `data.Authorization`. Se toleran variantes
    // históricas/planas por si el backend cambia la envoltura.
    String token = '';
    if (data.isNotEmpty) {
      token = JsonUtils.str(data, ['Authorization', 'token', 'jwt']);
    }
    if (token.isEmpty) {
      token = JsonUtils.str(
          j, ['Authorization', 'token', 'accessToken', 'access_token', 'jwt']);
    }

    // ── Usuario (profile) ─────────────────────────────────────────────
    // Ubicación oficial: `data.profile` (objeto con name/lastName/email...).
    dynamic userRaw;
    if (data.isNotEmpty) {
      userRaw = data['profile'] ?? data['user'] ?? data['client'];
    }
    if (userRaw is! Map) {
      userRaw = j['user'] ?? j['profile'] ?? j['client'] ?? j['perfil'];
    }
    UserModel? user;
    if (userRaw is Map) {
      user = UserModel.fromJson(Map<String, dynamic>.from(userRaw));
    }

    return AuthResponseModel(token: token, user: user);
  }
}
