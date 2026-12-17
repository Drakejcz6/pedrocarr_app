import '../../core/network/api_exception.dart';
import '../../core/offline/offline_cache.dart';
import '../models/search_request_model.dart';
import '../models/trip_model.dart';
import '../services/search_service.dart';

/// Repositorio de búsqueda con caché offline por consulta: si la misma
/// búsqueda se repite sin conexión, se muestran los resultados guardados.
class SearchRepository {
  SearchRepository._();

  static final SearchRepository instance = SearchRepository._();

  /// Servicio con el payload oficial de `/search-front` (verificado en
  /// vivo), el filtro de viajes reservables y la conversión de moneda.
  final SearchService _service = SearchService.instance;

  /// Caché offline por consulta.
  final OfflineCache _cache = OfflineCache.instance;

  /// Busca viajes disponibles.
  ///
  /// Delega el `POST /search-front` en [SearchService.search], que:
  ///  - envía el payload oficial verificado (`buildRequestBody`) — el
  ///    `toApiPayload()` del modelo producía un 500 (`"day" undefined`) y
  ///    su propia docstring ya lo desaconsejaba;
  ///  - filtra los viajes reservables (`contractSegmentPriceByDayId != 0`);
  ///  - convierte los precios CUP → moneda de la búsqueda
  ///    (`CurrencyConfigService.convertTrips`, tasas de
  ///    `/config/currencyMarketable`).
  /// Aquí queda solo la capa de caché offline por consulta.
  Future<List<TripModel>> search(SearchRequestModel request) async {
    try {
      final trips = await _service.search(request);

      // Cache para uso offline (si OfflineCache está configurado).
      // Si la caché falla, no bloquea la búsqueda online.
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
