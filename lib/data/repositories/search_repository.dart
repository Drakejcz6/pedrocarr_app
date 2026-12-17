import 'package:dio/dio.dart';

import '../../core/config/api_config.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/dio_client.dart';
import '../../core/offline/offline_cache.dart';
import '../models/search_request_model.dart';
import '../models/trip_model.dart';
import '../services/search_service.dart';

/// Repositorio de búsqueda con caché offline por consulta: si la misma
/// búsqueda se repite sin conexión, se muestran los resultados guardados.
class SearchRepository {
  SearchRepository._();

  static final SearchRepository instance = SearchRepository._();

  /// Cliente Dio único de la app (con AuthInterceptor + ErrorInterceptor).
  final Dio _dio = DioClient.dio;

  /// Servicio de búsqueda (mantenido por si otros flujos lo usan).
  final SearchService _service = SearchService.instance;

  /// Caché offline por consulta.
  final OfflineCache _cache = OfflineCache.instance;

  /// Busca viajes disponibles.
  ///
  /// El backend (`POST /search-front`) devuelve:
  ///
  /// ```json
  /// {
  ///   "meta": { "pagination": {} },
  ///   "data": {
  ///     "failedInCombination": false,
  ///     "ContractSegmentPriceByDays": [ { …TripModel… }, … ],
  ///     "travels": [[81961],[125139],…],
  ///     "delays": [ {"travel":81961}, … ],
  ///     "Places": [ … ],
  ///     "TypeStops": [ … ],
  ///     "dataType": "oneWayTrip"
  ///   }
  /// }
  /// ```
  ///
  /// El array de viajes está en `data.ContractSegmentPriceByDays` (no
  /// en `data` directo). Cada elemento se parsea con `TripModel.fromJson`.
  Future<List<TripModel>> search(SearchRequestModel request) async {
    try {
      final response = await _dio.post(
        ApiConfig.searchFront,
        data: request.toApiPayload(),
      );

      final root = response.data;
      if (root is! Map) return <TripModel>[];

      final data = root['data'];
      if (data is! Map) return <TripModel>[];

      final tripsRaw = data['ContractSegmentPriceByDays'];
      if (tripsRaw is! List) return <TripModel>[];

      final currency = request.currency;
      final trips = tripsRaw
          .whereType<Map>()
          .map((e) => TripModel.fromJson(
                Map<String, dynamic>.from(e),
                currency: currency,
              ))
          .toList(growable: false);

      // Cache para uso offline (si OfflineCache está configurado).
      // Si la caché no está implementada o falla, no bloquea la
      // búsqueda online.
      try {
        await _cache.saveSearchResults(request, trips);
      } catch (_) {
        // Ignorar errores de caché: la búsqueda online ya tuvo éxito.
      }

      return trips;
    } on ConnectionException {
      // Sin red: intentar devolver caché.
      try {
        final cached = await _cache.getSearchResults(request);
        if (cached != null && cached.isNotEmpty) {
          return cached;
        }
      } catch (_) {
        // Si la caché también falla, propagar el error original.
      }
      rethrow;
    }
  }
}
