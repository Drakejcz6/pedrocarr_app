import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'auth_interceptor.dart';
import 'error_interceptor.dart';
import '../config/api_config.dart';

/// Cliente Dio único de la aplicación con los headers base del backend
/// y los interceptores de autenticación y de errores.
class DioClient {
  DioClient._();

  static final Dio dio = _build();

  static Dio _build() {
    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
        responseType: ResponseType.json,
        headers: ApiConfig.baseHeaders(),
        // Solo 2xx es éxito: los 4xx/5xx llegan como DioException al
        // ErrorInterceptor, que convierte el `errors[{field,title,code}]`
        // del backend en ApiException (con errores por campo para la UI)
        // y cierra la sesión ante un 401 (token expirado).
        // (Antes se aceptaban los 4xx como "respuesta válida": el
        // interceptor de errores nunca se ejecutaba y los fieldErrors y
        // el logout automático quedaban desactivados.)
        validateStatus: (status) =>
            status != null && status >= 200 && status < 300,
      ),
    );

    // Interceptors
    dio.interceptors.addAll([
      AuthInterceptor(),
      ErrorInterceptor(),
      if (kDebugMode) _buildLoggingInterceptor(),
    ]);

    return dio;
  }

  /// Interceptor de logging para desarrollo.
  /// Muestra todas las peticiones y respuestas en la consola.
  static Interceptor _buildLoggingInterceptor() {
    return InterceptorsWrapper(
      onRequest: (options, handler) {
        debugPrint(
            '╔═══════════════════════════════════════════════════════════');
        debugPrint('║ 🚀 REQUEST: ${options.method} ${options.uri}');
        debugPrint('║ Headers: ${options.headers}');
        if (options.data != null) {
          debugPrint('║ Body: ${options.data}');
        }
        if (options.queryParameters.isNotEmpty) {
          debugPrint('║ Query: ${options.queryParameters}');
        }
        debugPrint(
            '╚═══════════════════════════════════════════════════════════');
        return handler.next(options);
      },
      onResponse: (response, handler) {
        debugPrint(
            '╔═══════════════════════════════════════════════════════════');
        debugPrint(
            '║ ✅ RESPONSE: ${response.statusCode} ${response.requestOptions.uri}');
        debugPrint('║ Data: ${response.data}');
        debugPrint(
            '╚═══════════════════════════════════════════════════════════');
        return handler.next(response);
      },
      onError: (error, handler) {
        debugPrint(
            '╔═══════════════════════════════════════════════════════════');
        debugPrint(
            '║ ❌ ERROR: ${error.response?.statusCode} ${error.requestOptions.uri}');
        debugPrint('║ Message: ${error.message}');
        if (error.response?.data != null) {
          debugPrint('║ Response: ${error.response?.data}');
        }
        debugPrint(
            '╚═══════════════════════════════════════════════════════════');
        return handler.next(error);
      },
    );
  }
}
