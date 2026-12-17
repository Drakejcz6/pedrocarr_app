import '../../core/utils/date_formatter.dart';

/// Parámetros de una búsqueda de viajes: origen, destino, fecha,
/// cantidad de pasajeros y moneda activa.
///
/// La app usa este modelo en dos direcciones:
/// 1. **Persistencia offline** (`toJson` / `fromJson`): guarda la última
///    búsqueda en `OfflineCache` para poder repetirla sin red.
/// 2. **Payload de la API** (`toApiPayload`): construye el JSON que
///    espera `POST /search-front` (estructura descubierta contra la
///    API real; ver notas en el método).
class SearchRequestModel {
  final int originId;
  final String originName;
  final int destinationId;
  final String destinationName;
  final DateTime date;
  final int passengers;
  final String currency;

  const SearchRequestModel({
    required this.originId,
    required this.originName,
    required this.destinationId,
    required this.destinationName,
    required this.date,
    this.passengers = 1,
    this.currency = 'CUP',
  });

  /// Etiqueta de ruta legible para UI ("LA HABANA → CIEGO DE ÁVILA").
  String get routeLabel => '$originName → $destinationName';

  /// Fecha legible para UI ("viernes, 13 dic 2026").
  String get dateLabel => DateFormatter.fullDate(date);

  // ── Payload API ────────────────────────────────────────────────────

  /// Payload para `POST /search-front`.
  ///
  /// Estructura según los errores de validación observados en la API:
  /// - `capacity.adults` y `capacity.children` deben ser **arrays** de
  ///   enteros (no números sueltos). El backend valida con
  ///   `Arreglo esperado` si se envían como `int`.
  /// - `travels` es un **array** con al menos un elemento. Cada
  ///   elemento debe llevar `OriginId` y `DestinationId` como
  ///   `INTEGER` (confirmado: `INTEGER esperado` en validación).
  /// - `day` es la fecha del viaje en formato `YYYY-MM-DD`.
  /// - `currency` es la moneda activa (CUP / EUR / USD).
  ///
  /// ⚠️ **Nota importante**:
  ///
  /// Durante las pruebas contra la API con este payload exacto, el
  /// backend devolvió `500 WHERE parameter "day" has invalid
  /// "undefined" value`. **No pudimos reproducir el payload que la
  /// app envía con éxito** (el que devolvió el `ContractSegmentPriceByDays`
  /// con 5 viajes completos). Ese payload tiene alguna diferencia
  /// estructural que no logramos identificar (posiblemente `travels`
  /// en otro formato, o `day` en una ubicación distinta, o campos
  /// adicionales).
  ///
  /// **Recomendación**: usar `SearchService.search()` (que ya tiene el
  /// payload correcto y probado) en lugar de `_dio.post` directo con
  /// este método. `toApiPayload()` queda como referencia/documentación
  /// del contrato esperado y para tests ad-hoc.
  ///
  /// Si decides usar `_dio.post` directo y recibes el 500, captura el
  /// payload real desde `DevTools → Network → search-front → Request`
  /// en tu app funcionando y ajusta este método.
  Map<String, dynamic> toApiPayload() {
    final dateStr = _isoDate(date);
    return {
      'capacity': {
        // Array de ints (no número): el backend valida "Arreglo esperado".
        'adults': List<int>.filled(passengers, 1),
        'children': <int>[],
      },
      'currency': currency,
      'travels': [
        {
          'OriginId': originId,
          'DestinationId': destinationId,
          'day': dateStr,
        },
      ],
    };
  }

  // ── Serialización para caché offline ──────────────────────────────

  /// Serialización a JSON para `OfflineCache`.
  ///
  /// Los nombres de campo siguen `snake_case` para que la caché sea
  /// legible y estable entre versiones.
  Map<String, dynamic> toJson() => {
        'origin_id': originId,
        'origin_name': originName,
        'destination_id': destinationId,
        'destination_name': destinationName,
        'date': date.toIso8601String(),
        'passengers': passengers,
        'currency': currency,
      };

  /// Reconstruye desde el JSON de la caché offline.
  factory SearchRequestModel.fromJson(Map<String, dynamic> j) {
    return SearchRequestModel(
      originId: j['origin_id'] as int,
      originName: j['origin_name'] as String? ?? '',
      destinationId: j['destination_id'] as int,
      destinationName: j['destination_name'] as String? ?? '',
      date: DateTime.parse(j['date'] as String),
      passengers: j['passengers'] as int? ?? 1,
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
          passengers == other.passengers &&
          currency == other.currency);

  @override
  int get hashCode => Object.hash(
        originId,
        destinationId,
        _dayKey(date),
        passengers,
        currency,
      );

  static int _dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  @override
  String toString() =>
      'SearchRequestModel(route: $routeLabel, date: ${_isoDate(date)}, '
      'passengers: $passengers, currency: $currency)';
}
