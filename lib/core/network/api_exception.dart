import 'package:dio/dio.dart';

/// Error de conectividad (sin internet / timeout).
///
/// Extiende [DioException] para poder viajar por el pipeline de
/// interceptores de dio 5 y llegar a los repositorios/providers
/// como tipo propio (`on ConnectionException catch ...`).
class ConnectionException extends DioException {
  ConnectionException({
    required super.requestOptions,
    super.message,
  }) : super(type: DioExceptionType.connectionError);

  /// Texto no nulo apto para UI (sobrescribe el campo anulable de Dio).
  @override
  String get message =>
      super.message ?? 'Sin conexión a internet. Comprueba tu red y vuelve a intentarlo.';

  @override
  String toString() => message;
}

/// Error devuelto por la API (4xx/5xx) con posible detalle por campo,
/// mapeado desde el formato del backend:
/// `{"errors":[{"field":"...","title":"...","code":"..."}]}`.
class ApiException extends DioException {
  final String? field;
  final String? title;
  final String? code;
  final int? statusCode;

  /// Errores por campo: `{'email': 'El correo no es válido', ...}`
  final Map<String, String> fieldErrors;

  final String fallbackMessage;

  ApiException({
    required super.requestOptions,
    this.field,
    this.title,
    this.code,
    this.statusCode,
    this.fieldErrors = const {},
    this.fallbackMessage = 'Ha ocurrido un error inesperado.',
    super.response,
    super.error,
    super.type = DioExceptionType.badResponse,
    super.message,
  }) : super();

  /// Para errores generados fuera de una respuesta HTTP (validaciones
  /// locales tras un 2xx, estados inesperados, etc.).
  factory ApiException.simple(String message) {
    return ApiException(
      requestOptions: RequestOptions(path: '/local'),
      fallbackMessage: message,
      type: DioExceptionType.unknown,
      message: message,
    );
  }

  factory ApiException.fromResponse(
    RequestOptions requestOptions,
    int? statusCode,
    dynamic data, {
    Response? response,
  }) {
    final Map<String, String> fields = {};
    String? title;
    String? field;
    String? code;

    if (data is Map) {
      final errors = data['errors'];
      if (errors is List) {
        for (final e in errors) {
          if (e is Map) {
            // El validador del backend prefija los campos con un punto
            // (".email", ".pin"): se limpia para que la UI pueda buscar
            // el error por nombre de campo ("email").
            var f = e['field']?.toString() ?? '';
            if (f.startsWith('.')) f = f.substring(1);
            final t = e['title']?.toString();
            if (f.isNotEmpty && t != null && t.isNotEmpty) {
              fields[f] = t;
            }
            title ??= (t != null && t.isNotEmpty ? t : null);
            field ??= (f.isNotEmpty ? f : null);
            code ??= e['code']?.toString();
          }
        }
      }
      title ??= data['message']?.toString();
      title ??= data['error']?.toString();
      code ??= data['code']?.toString();
    }

    final byStatus = switch (statusCode) {
      401 => 'Credenciales incorrectas o sesión expirada.',
      403 => 'No tienes permisos para realizar esta acción.',
      404 => 'Recurso no encontrado.',
      422 => 'Revisa los datos del formulario.',
      _ when statusCode != null && statusCode >= 500 =>
        'Error del servidor. Inténtalo de nuevo más tarde.',
      _ => 'Ha ocurrido un error inesperado.',
    };

    return ApiException(
      requestOptions: requestOptions,
      response: response,
      field: (field != null && field.isNotEmpty) ? field : null,
      title: title,
      code: code,
      statusCode: statusCode,
      fieldErrors: fields,
      fallbackMessage: (title != null && title.isNotEmpty) ? title : byStatus,
      error: data,
    );
  }

  /// Mensaje apto para mostrar al usuario.
  String get friendlyMessage {
    if (title != null && title!.isNotEmpty) return title!;
    if (fieldErrors.isNotEmpty) {
      final first = fieldErrors.values.first;
      if (first.isNotEmpty) return first;
    }
    return fallbackMessage;
  }

  @override
  String toString() => friendlyMessage;
}

/// Mensaje de error amigable para cualquier excepción de la app.
String friendlyError(Object error) {
  if (error is ConnectionException) return error.message;
  if (error is ApiException) return error.friendlyMessage;
  if (error is DioException) {
    return error.message ?? 'Error de red inesperado. Inténtalo de nuevo.';
  }
  if (error is FormatException) return 'Datos recibidos con formato incorrecto.';
  return 'Ha ocurrido un error inesperado. Inténtalo de nuevo.';
}
