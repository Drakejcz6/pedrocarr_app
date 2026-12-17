import 'package:flutter/foundation.dart' show listEquals;

import '../../core/utils/date_formatter.dart';

/// Parámetros de una búsqueda de viajes: origen, destino, fecha,
/// composición del grupo (adultos + edades de los niños) y moneda.
///
/// La app usa este modelo en dos direcciones:
/// 1. **Persistencia offline** (`toJson` / `fromJson`): guarda la última
///    búsqueda en `OfflineCache` para poder repetirla sin red.
/// 2. **Payload de la API** (`toApiPayload`): capacidad del grupo para
///    `POST /search-front`. En producción el payload lo construye
///    `SearchService.buildRequestBody` (verificado en vivo); este método
///    queda como referencia del contrato verificado.
class SearchRequestModel {
  final int originId;
  final String originName;
  final int destinationId;
  final String destinationName;
  final DateTime date;

  /// Adultos del grupo (12 años o más según el picker).
  final int adults;

  /// Edades de los niños (2–11), una entrada por niño. El backend
  /// aplica la tarifa de niño a cada edad menor de 12 (verificado en
  /// vivo 2026-12-17: edad 8 → priceChild; edad 12 → priceAdult).
  final List<int> childrenAges;

  final String currency;

  const SearchRequestModel({
    required this.originId,
    required this.originName,
    required this.destinationId,
    required this.destinationName,
    required this.date,
    this.adults = 1,
    this.childrenAges = const <int>[],
    this.currency = 'CUP',
  });

  /// Total de pasajeros (adultos + niños). Se mantiene como getter
  /// porque lecturas previas dependen de él (el wizard de reserva con
  /// `startWizard(initialPassengers: ...)` y la clave de la caché de
  /// búsqueda de `OfflineCache`).
  int get passengers => adults + childrenAges.length;

  /// Etiqueta de ruta legible para UI ("LA HABANA → CIEGO DE ÁVILA").
  String get routeLabel => '$originName → $destinationName';

  /// Fecha legible para UI ("viernes, 13 dic 2026").
  String get dateLabel => DateFormatter.fullDate(date);

  // ── Payload API ────────────────────────────────────────────────────

  /// Payload de referencia para `POST /search-front` con el shape
  /// VERIFICADO en vivo (2026-12-17, respondió 200 y aplicó la tarifa
  /// de niño según la edad):
  /// - `capacity.adults`: array de objetos `{ "numberOfSeats": 1 }`.
  /// - `capacity.children`: array de objetos `{ "age": <2-11> }`, uno
  ///   por niño; `childrenQuantity` lo acompaña.
  /// - `departureDate` en ISO `YYYY-MM-DDT00:00:00.000Z`.
  ///
  /// En producción se usa `SearchService.buildRequestBody` (mismo
  /// shape); este método queda como documentación ejecutable del
  /// contrato para tests ad-hoc.
  Map<String, dynamic> toApiPayload() {
    final dateStr = _isoDate(date);
    return {
      'SucursalToken': '1', // = ApiConfig.sucursalToken
      'travelType': 'oneWayTrip',
      'capacity': {
        'childrenQuantity': childrenAges.length,
        'children': <Map<String, dynamic>>[
          for (final age in childrenAges) <String, dynamic>{'age': age},
        ],
        'adults': List<Map<String, dynamic>>.generate(
          adults,
          (_) => <String, dynamic>{'numberOfSeats': 1},
          growable: false,
        ),
      },
      'OriginReservationId': null,
      'currency': currency,
      'travels': [
        {
          'OriginId': originId,
          'order': 0,
          'DestinationId': destinationId,
          'departureDate': '${dateStr}T00:00:00.000Z',
          'SubPlaceId': null,
        },
      ],
    };
  }

  // ── Serialización para caché offline ──────────────────────────────

  /// Serialización a JSON para `OfflineCache`.
  ///
  /// Los nombres de campo siguen `snake_case` para que la caché sea
  /// legible y estable entre versiones. Se incluye también `passengers`
  /// (total) por legibilidad y compatibilidad con cachés previas.
  Map<String, dynamic> toJson() => {
        'origin_id': originId,
        'origin_name': originName,
        'destination_id': destinationId,
        'destination_name': destinationName,
        'date': date.toIso8601String(),
        'adults': adults,
        'children_ages': childrenAges,
        'passengers': passengers,
        'currency': currency,
      };

  /// Reconstruye desde el JSON de la caché offline. Las cachés escritas
  /// por versiones previas (solo `passengers`, sin composición) se leen
  /// como un grupo de adultos.
  factory SearchRequestModel.fromJson(Map<String, dynamic> j) {
    final rawAges = j['children_ages'];
    final int adultsFromCache =
        (j['adults'] as int?) ?? (j['passengers'] as int?) ?? 1;
    return SearchRequestModel(
      originId: j['origin_id'] as int,
      originName: j['origin_name'] as String? ?? '',
      destinationId: j['destination_id'] as int,
      destinationName: j['destination_name'] as String? ?? '',
      date: DateTime.parse(j['date'] as String),
      adults: adultsFromCache.clamp(1, 6).toInt(),
      childrenAges: rawAges is List
          ? rawAges.whereType<int>().toList(growable: false)
          : const <int>[],
      currency: j['currency'] as String? ?? 'CUP',
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────

  /// `DateTime` → `YYYY-MM-DD` (formato que espera la API).
  static String _isoDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  // ── Equality (útil para claves de caché) ──────────────────────────

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SearchRequestModel &&
          originId == other.originId &&
          destinationId == other.destinationId &&
          _dayKey(date) == _dayKey(other.date) &&
          adults == other.adults &&
          listEquals(childrenAges, other.childrenAges) &&
          currency == other.currency);

  @override
  int get hashCode => Object.hash(
        originId,
        destinationId,
        _dayKey(date),
        adults,
        Object.hashAll(childrenAges),
        currency,
      );

  static int _dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  @override
  String toString() =>
      'SearchRequestModel(route: $routeLabel, date: ${_isoDate(date)}, '
      'adults: $adults, children: ${childrenAges.length}, '
      'currency: $currency)';
}