import 'package:dio/dio.dart';

import '../../core/constants/app_constants.dart';
import '../../core/config/api_config.dart';
import '../../core/network/dio_client.dart';
import '../../core/utils/json_utils.dart';
import '../models/search_request_model.dart';
import '../models/trip_model.dart';
import 'currency_config_service.dart';

/// Búsqueda de viajes: `POST /search-front`.
///
/// Payload oficial (VERIFICADO EN VIVO, 2026-12-14 — respondió 200 con
/// este formato exacto):
///
/// ```json
/// {
///   "SucursalToken": "1",
///   "travelType": "oneWayTrip",
///   "capacity": {
///     "childrenQuantity": 0,
///     "children": [],
///     "adults": [{ "numberOfSeats": 1 }]
///   },
///   "OriginReservationId": null,
///   "currency": "CUP",
///   "travels": [{
///     "OriginId": 2,
///     "order": 0,
///     "DestinationId": 11,
///     "departureDate": "2027-01-02T00:00:00.000Z",
///     "SubPlaceId": null
///   }]
/// }
/// ```
///
/// Notas verificadas:
///  - `capacity.childrenQuantity` acompaña a `children[]` (formato
///    canónico del validador; el backend también acepta el payload sin
///    él, pero se envía para replicar la forma oficial).
///  - `departureDate` acepta ISO con guiones (`T00:00:00.000Z`) y la
///    fecha canónica `AAAA/MM/DD` (ambas probadas: 200).
///  - **PRECIOS**: la respuesta SIEMPRE llega en CUP (con cabecera o
///    payload `currency: USD/EUR`, `priceAdult` sigue siendo 24000). La
///    conversión a la moneda del usuario se hace EN EL CLIENTE con el
///    `exchangeRate` de `/config/currencyMarketable` (1 EUR = 1000 CUP).
///
/// Respuesta: `{ meta, data: { ContractSegmentPriceByDays: [...], travels:
/// matriz interna de ids, Places, TypeStops } }`. La lista de viajes de la
/// UI es `data.ContractSegmentPriceByDays` (NO `data.travels`, que es una
/// matriz interna de ids por día).
class SearchService {
  SearchService._();

  static final SearchService instance = SearchService._();

  Dio get _dio => DioClient.dio;

  /// Construye el body oficial de `/search-front` para una búsqueda de
  /// solo-ida con [SearchRequestModel.adults] adultos y las edades de
  /// [SearchRequestModel.childrenAges] niños.
  ///
  /// En el payload oficial cada adulto es una entrada del array `adults`
  /// con `numberOfSeats: 1` (2 = asiento doble) y cada niño una entrada
  /// de `children` con su `age` (VERIFICADO en vivo 2026-12-17: la edad
  /// decide la tarifa — 8 años → priceChild, 12 años → priceAdult).
  static Map<String, dynamic> buildRequestBody(SearchRequestModel request) {
    final String mm = request.date.month.toString().padLeft(2, '0');
    final String dd = request.date.day.toString().padLeft(2, '0');
    final String dateStr =
        '${request.date.year}-$mm-${dd}T00:00:00.000Z';

    final int adults =
        request.adults.clamp(1, AppConstants.maxPassengers).toInt();
    final List<int> childrenAges = request.childrenAges
        .take(AppConstants.maxPassengers - adults)
        .toList(growable: false);

    return <String, dynamic>{
      'SucursalToken': '${ApiConfig.sucursalToken}',
      'travelType': 'oneWayTrip',
      'capacity': <String, dynamic>{
        // Shape de children VERIFICADO en vivo (2026-12-17):
        // [{ "age": 8 }] → 200 y el backend aplica priceChild
        // (2 adultos + 1 niño de 8 → finalPrice 60000 = 2×24000 + 12000).
        // Edad ≥12 → tarifa de adulto; el picker limita a 2–11.
        'childrenQuantity': childrenAges.length,
        'adults': List<Map<String, dynamic>>.generate(
          adults,
          (_) => <String, dynamic>{'numberOfSeats': 1},
          growable: false,
        ),
        'children': <Map<String, dynamic>>[
          for (final age in childrenAges) <String, dynamic>{'age': age},
        ],
      },
      'OriginReservationId': null,
      'currency': request.currency,
      'travels': <Map<String, dynamic>>[
        <String, dynamic>{
          'OriginId': request.originId,
          'order': 0,
          'DestinationId': request.destinationId,
          'departureDate': dateStr,
          'SubPlaceId': null,
        },
      ],
    };
  }

  Future<List<TripModel>> search(SearchRequestModel request) async {
    final response = await _dio.post(
      ApiConfig.searchFront,
      data: buildRequestBody(request),
    );

    final data = response.data;
    List<Map<String, dynamic>> raw = const <Map<String, dynamic>>[];
    if (data is List) {
      raw = data
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList(growable: false);
    } else if (data is Map) {
      final root = Map<String, dynamic>.from(data);
      // Formato oficial: { meta, data: { ContractSegmentPriceByDays: [...] } }
      final inner = JsonUtils.map(root, ['data']);
      raw = JsonUtils.listMap(inner, ['ContractSegmentPriceByDays']);
      // Tolerancia con formatos históricos; nunca `travels`, que en el
      // payload oficial es la matriz interna de ids por día.
      if (raw.isEmpty) {
        raw = JsonUtils.listMap(inner, ['salidas', 'results', 'trips']);
      }
      if (raw.isEmpty) {
        raw = JsonUtils.listMap(root, ['ContractSegmentPriceByDays']);
      }
      if (raw.isEmpty) {
        final flat = root['data'];
        if (flat is List) {
          raw = flat
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList(growable: false);
        }
      }
    }

    final trips = raw
        .map((m) => TripModel.fromJson(m, currency: request.currency))
        .toList(growable: false);

    // Solo viajes con id de segmento válido (necesario para reservar:
    // el `id` del ContractSegmentPriceByDay se envía como
    // `ContractSegmentPriceByDayId` al crear la reserva).
    final valid = trips.where((t) => t.contractSegmentPriceByDayId != 0).toList();

    // ── Conversión de moneda (en el CLIENTE) ────────────────────────
    // La API devuelve los precios SIEMPRE en CUP (verificado en vivo:
    // con `currency: USD` en payload y cabecera, `priceAdult` sigue
    // siendo 24000). Se convierten al convertirla a la moneda de la
    // búsqueda con el `exchangeRate` oficial (base EUR, 1000 CUP).
    if (request.currency.toUpperCase() != 'CUP') {
      return CurrencyConfigService.instance.convertTrips(valid, to: request.currency);
    }
    return valid;
  }
}