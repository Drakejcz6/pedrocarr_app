import 'package:dio/dio.dart';

import '../../core/config/api_config.dart';
import '../../core/network/dio_client.dart';
import '../models/destination_model.dart';
import '../models/document_type_model.dart';
import '../models/origin_model.dart';

/// Catálogos: lugares de viaje (orígenes/destinos) y tipos de documento.
///
/// ── Endpoints VERIFICADOS EN VIVO (2026-12-14) ─────────────────────────
///  - `GET /travel-place`  → los 20 lugares activos con `id`, `name{es,en}`
///    e `image`. Es el catálogo REAL de la web oficial: sus ids son los
///    `OriginId`/`DestinationId` de `search-front`
///    (`destination-front`/`origin-front` responden 404: rutas fantasma).
///  - `GET /landing-place` → mismos lugares + `Province.name` (para el
///    carrusel del home agrupado por provincia).
///  - `GET /document-type` → tipos de documento (CI, Pasaporte...).
class CatalogService {
  CatalogService._();

  static final CatalogService instance = CatalogService._();

  Dio get _dio => DioClient.dio;

  /// Lugares de viaje (autocompletado de origen/destino).
  ///
  /// La web pide `limit=0&offset=0` y filtra por `name` (CONTIENE,
  /// insensible a mayúsculas) mientras el usuario teclea.
  Future<List<OriginModel>> getOrigins({String? name}) async {
    final response = await _dio.get(
      ApiConfig.travelPlace,
      queryParameters: <String, dynamic>{
        'limit': 0,
        'offset': 0,
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      },
    );
    return _parseList(response.data, OriginModel.fromJson);
  }

  /// Destinos con imagen del CDN (usa los mismos lugares de travel-place).
  Future<List<DestinationModel>> getDestinations({String? name}) async {
    final response = await _dio.get(
      ApiConfig.travelPlace,
      queryParameters: <String, dynamic>{
        'limit': 0,
        'offset': 0,
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      },
    );
    return _parseList(response.data, DestinationModel.fromJson);
  }

  /// Destinos del home con provincia (`GET /landing-place`), verificado
  /// en vivo: cada lugar trae `Province.name.es` para agrupar por región.
  Future<List<DestinationModel>> getLandingPlaces() async {
    final response = await _dio.get(ApiConfig.landingPlace);
    return _parseList(response.data, DestinationModel.fromJson);
  }

  Future<List<DocumentTypeModel>> getDocumentTypes() async {
    final response = await _dio.get(
      ApiConfig.documentTypes,
      queryParameters: {'limit': 0},
    );
    return _parseList(response.data, DocumentTypeModel.fromJson);
  }

  /// Acepta tanto `[{...}]` como `{"data":[{...}]}` / `{"results":[...]}`.
  static List<T> _parseList<T>(
    dynamic data,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    List<dynamic> raw = [];
    if (data is List) {
      raw = data;
    } else if (data is Map) {
      final inner = data['data'] ?? data['results'] ?? data['list'];
      if (inner is List) raw = inner;
    }
    return raw
        .whereType<Map>()
        .map((m) => fromJson(Map<String, dynamic>.from(m)))
        .toList(growable: false);
  }
}
