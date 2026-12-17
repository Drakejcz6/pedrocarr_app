import 'package:dio/dio.dart';

import '../config/api_config.dart';
import '../storage/session_manager.dart';
import '../storage/token_storage.dart';

/// Añade a cada petición el token de sesión (sin prefijo "Bearer "),
/// la moneda y el idioma actuales del usuario.
///
/// Si la petición ya trae un header `Authorization: Basic ...` (login),
/// no se sobrescribe.
class AuthInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final existing = options.headers['Authorization']?.toString();
    final isBasic = existing != null && existing.startsWith('Basic ');

    if (!isBasic) {
      final token = TokenStorage.instance.token;
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] =
            ApiConfig.useBearerPrefix ? 'Bearer $token' : token;
      }
    }

    options.headers['currency'] = SessionManager.instance.currency;
    options.headers['language'] = SessionManager.instance.language;

    handler.next(options);
  }
}
