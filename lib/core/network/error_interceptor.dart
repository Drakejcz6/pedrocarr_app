import 'dart:io';

import 'package:dio/dio.dart';

import 'api_exception.dart';
import '../storage/session_manager.dart';

/// Transforma los errores de red en excepciones amigables:
///  - Sin conexión / timeout  → [ConnectionException]
///  - Respuesta 4xx/5xx       → [ApiException] (parsea `errors[]`)
///
/// Además, un 401 en cualquier endpoint (excepto el login) cierra la
/// sesión automáticamente (token inválido/expirado).
class ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final statusCode = err.response?.statusCode;

    // 401 → cierre de sesión forzado (excepto intento de login).
    final isLogin = err.requestOptions.uri.path.contains('/auth/login');
    if (statusCode == 401 && !isLogin) {
      SessionManager.instance.forceLogout();
    }

    // Errores de conectividad.
    final type = err.type;
    final hasNoResponse = err.response == null;
    if (type == DioExceptionType.connectionError ||
        type == DioExceptionType.connectionTimeout ||
        type == DioExceptionType.sendTimeout ||
        type == DioExceptionType.receiveTimeout) {
      handler.reject(ConnectionException(requestOptions: err.requestOptions));
      return;
    }

    if (hasNoResponse && (err.error is SocketException || err.error is HttpException)) {
      handler.reject(ConnectionException(requestOptions: err.requestOptions));
      return;
    }

    // Error con respuesta del servidor.
    if (err.response != null) {
      handler.reject(ApiException.fromResponse(
        err.requestOptions,
        statusCode,
        err.response?.data,
        response: err.response,
      ));
      return;
    }

    handler.reject(err);
  }
}
