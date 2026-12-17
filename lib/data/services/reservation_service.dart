import 'package:dio/dio.dart';

import '../../core/config/api_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/dio_client.dart';
import '../models/passenger_model.dart';
import '../models/reservation_model.dart';
import '../models/trip_model.dart';

/// Reservas: crear, listar, detalle y cancelar.
///
/// ── Endpoints VERIFICADOS contra el bundle oficial de www.pedrocarr.com
/// (2026-12-15) ─────────────────────────────────────────────────────────
/// El servicio `ReservationsService` de la web oficial define:
///  - `url = apiUrl + "reservation-group"`
///  - `urlId = apiUrl + "reservation-group/:id"`
///  - `paymentUrl = apiUrl + "payment"`
///  - `refundRequestUrl = apiUrl + "refund-request"`
///  - `urlStandByCheck = apiUrl + "payment/check-standby/:id"`
///
///  - Crear: `POST /reservation-group` con el payload EXACTO del wizard
///    oficial:
///    ```json
///    {
///      "Members": [ { "name", "lastName", "FirstDocumentTypeId": 1,
///                     "FirstDocumentValue", "genre", "birthDay",
///                     "FirstDocumentExpireAt", "PhoneCallingCodeId": 53,
///                     "type": "adult", "typeAge": "adult" } ],
///      "Reservations": [ {
///        "ContractSegmentPriceByDayId": <id>,
///        "order": 0,
///        "SubPlaceDestinationId": null,
///        "SubPlaceOriginId": null,
///        "Members": [ { "numberOfSeats": 1, "index": 0, "type": "adult",
///                       "typeAge": "adult", "uuid": "53464",
///                       "Supplements": [], "baggage": 0 } ],
///        "Datatrip": { "PlaceDestination", "PlaceOrigin", "departureTime",
///                      "departureDate", "arrivalDate", "arrivalTime" }
///      } ],
///      "language": "es",
///      "Contact": { "name", "phone", "email", "PhoneCallingCodeId": 53 },
///      "currency": "CUP",
///      "travelType": "oneWayTrip"
///    }
///    ```
///    La respuesta trae `data.ReservationGroupId` + `data.ReservationIds`.
///  - Mis reservas: `GET /reservation-group?order=-updatedAt&limit&offset`
///    (la web añade filtros `filter[$and][status]=...` por pestaña).
///  - Detalle: `GET /reservation-group/{id}`.
///  - Cancelar/reembolso: `POST /refund-request` con
///    `{ReservationGroupId, description}` (el `cancelReservationsGroup`
///    de la web oficial apunta a `refund-request`).
class ReservationService {
  ReservationService._();

  static final ReservationService instance = ReservationService._();

  Dio get _dio => DioClient.dio;

  /// Crea la reserva del grupo con `POST /reservation-group`, reproduciendo
  /// el payload del wizard oficial (wizard `reservation()` de la web).
  ///
  /// [trip] es el viaje elegido en la búsqueda (aporta el
  /// `ContractSegmentPriceByDayId` y los datos crudos del `Datatrip`);
  /// [passengers] son los `Members` con su `birthDay` y CI; el contacto
  /// viaja en `Contact` (se omite si no hay ni email ni teléfono, igual
  /// que en la web).
  Future<ReservationModel> createReservation({
    required TripModel trip,
    required List<PassengerModel> passengers,
    required String contactPhone,
    required String contactEmail,
    required String currency,
    required String language,
  }) async {
    final seats = <Map<String, dynamic>>[
      for (var i = 0; i < passengers.length; i++)
        <String, dynamic>{
          'numberOfSeats': 1,
          'index': i,
          // typeAge por pasajero (adult/child) según su fecha de
          // nacimiento: el backend también recibe `birthDay` y usa estos
          // campos para la tarifa; antes se hardcodeaba 'adult'.
          'type': passengers[i].technicalTypeAge,
          'typeAge': passengers[i].technicalTypeAge,
          'uuid': '53464', // constante del wizard oficial
          'Supplements': <dynamic>[],
          'baggage': 0,
        },
    ];

    // Datatrip: los mismos objetos/horarios que devuelve la búsqueda.
    final String day = trip.dayRaw.isNotEmpty
        ? trip.dayRaw
        : (trip.departureDate != null
            ? '${trip.departureDate!.year}-'
                '${trip.departureDate!.month.toString().padLeft(2, '0')}-'
                '${trip.departureDate!.day.toString().padLeft(2, '0')}'
            : '');

    final contactName = passengers.isNotEmpty
        ? passengers.first.firstName.trim()
        : '';
    final contactLastName = passengers.isNotEmpty
        ? passengers.first.lastName.trim()
        : '';
    final hasContact =
        contactPhone.trim().isNotEmpty || contactEmail.trim().isNotEmpty;

    final response = await _dio.post(
      ApiConfig.reservations,
      data: <String, dynamic>{
        'Members': passengers.map((p) => p.toReservationPayload()).toList(),
        'Reservations': <Map<String, dynamic>>[
          <String, dynamic>{
            'ContractSegmentPriceByDayId': trip.contractSegmentPriceByDayId,
            'order': 0,
            'SubPlaceDestinationId': null,
            'SubPlaceOriginId': null,
            'Members': seats,
            'Datatrip': <String, dynamic>{
              if (trip.placeDestinationRaw.isNotEmpty)
                'PlaceDestination': trip.placeDestinationRaw,
              if (trip.placeOriginRaw.isNotEmpty)
                'PlaceOrigin': trip.placeOriginRaw,
              'departureTime': trip.departureTimeSeg,
              if (day.isNotEmpty) 'departureDate': day,
              if (day.isNotEmpty) 'arrivalDate': day,
              'arrivalTime': trip.arrivalTimeSeg,
            },
          },
        ],
        'language': language,
        if (hasContact)
          'Contact': <String, dynamic>{
            if (contactName.isNotEmpty) 'name': contactName,
            if (contactLastName.isNotEmpty) 'lastName': contactLastName,
            'phone': contactPhone.trim(),
            'email': contactEmail.trim(),
            'PhoneCallingCodeId': PassengerModel.phoneCallingCodeId,
          },
        'currency': currency,
        'travelType': 'oneWayTrip',
      },
    );

    final data = response.data;
    if (data is Map) {
      final root = Map<String, dynamic>.from(data);
      final reservation = ReservationModel.fromJson(root);
      if (reservation.id.isNotEmpty) return reservation;
    }
    throw ApiException.simple(
        'La reserva no pudo ser confirmada por el servidor.');
  }

  /// Mis reservas: `GET /reservation-group?order=-updatedAt&limit&offset`
  /// (endpoint real de la web oficial; `reservation-front` responde 404).
  Future<List<ReservationModel>> getReservations({int limit = 20, int offset = 0}) async {
    final response = await _dio.get(
      ApiConfig.myReservations,
      queryParameters: <String, dynamic>{
        'order': '-updatedAt',
        'limit': limit,
        'offset': offset,
      },
    );

    final data = response.data;
    List<dynamic> raw = [];
    if (data is List) {
      raw = data;
    } else if (data is Map) {
      final inner = data['data'] ?? data['reservations'] ?? data['results'];
      if (inner is List) raw = inner;
    }

    return raw
        .whereType<Map>()
        .map((m) => ReservationModel.fromJson(Map<String, dynamic>.from(m)))
        .toList(growable: false);
  }

  /// Detalle: `GET /reservation-group/{id}`.
  Future<ReservationModel> getReservation(String id) async {
    final response = await _dio.get(ApiConfig.reservationDetail(id));
    final data = response.data;
    if (data is Map) {
      final root = Map<String, dynamic>.from(data);
      // La respuesta llega como {data: {grupo}} o con el grupo en la raíz.
      final inner = root['data'];
      final nested = inner is Map ? Map<String, dynamic>.from(inner) : null;
      final source = (nested != null && nested.isNotEmpty) ? nested : root;
      final reservation = ReservationModel.fromJson(source);
      if (reservation.id.isNotEmpty) return reservation;
    }
    throw ApiException.simple('No se pudo cargar la reserva.');
  }

  /// Cancelar (solicitud de reembolso): `POST /refund-request` con
  /// `{ReservationGroupId, description}` — el flujo oficial de cancelación
  /// de la web (`cancelReservationsGroup` → `refund-request`).
  Future<void> cancelReservation(String id, {String description = ''}) async {
    final int? groupId = int.tryParse(id);
    await _dio.post(
      ApiConfig.refundRequest,
      data: <String, dynamic>{
        if (groupId != null) 'ReservationGroupId': groupId,
        'description':
            description.isEmpty ? 'Cancelación solicitada desde la app' : description,
      },
    );
  }
}