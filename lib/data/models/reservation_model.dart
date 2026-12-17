import '../../core/utils/date_formatter.dart';
import '../../core/utils/json_utils.dart';
import 'passenger_model.dart';

/// Estado normalizado de una reserva.
enum ReservationStatus { pending, confirmed, cancelled, rejected, unknown }

/// Reserva de un usuario (grupo de reservas del backend:
/// `GET /reservation-group` / `GET /reservation-group/{id}`).
///
/// Formato REAL de la API (extraído del bundle oficial de
/// www.pedrocarr.com):
///
/// ```json
/// {
///   "id": 123, "status": "pending", "currency": "CUP",
///   "globalPrice": 24000, "updatedAt": "...",
///   "Reservations": [
///     {
///       "id": 456, "price": 24000, "status": "pending",
///       "ContractSegmentPriceByDay": {
///         "day": "2027-01-01",
///         "departureTimeSeg": 75600, "arrivalTimeSeg": 131700,
///         "PlaceOrigin": {...}, "PlaceDestination": {...}
///       },
///       "ReservationMembers": [ { "Member": { "name": "...", ... } } ]
///     }
///   ],
///   "Members": [ ... ], "ContactR": {...}
/// }
/// ```
///
/// La respuesta de CREAR (`POST /reservation-group`) trae
/// `data.ReservationGroupId` + `data.ReservationIds` (los ids que exige
/// `POST /payment` en `ReservationIds`).
class ReservationModel {
  final String id;

  /// Ids de las reservas individuales del grupo (para `POST /payment`).
  final List<String> reservationIds;

  final String code;
  final String statusRaw;
  final String originName;
  final String destinationName;

  /// Id del lugar de origen en el catálogo `travel-place`
  /// (si la API lo incluye; 0 si no).
  final int originId;

  /// Id del lugar de destino en el catálogo `travel-place`
  /// (si la API lo incluye; 0 si no).
  final int destinationId;

  /// Duración del trayecto en minutos (si la API la incluye; 0 si no).
  /// Alimenta la estimación de horarios del seguimiento en tiempo real.
  final int durationMinutes;

  final DateTime? departure;

  /// Hora textual de salida (`08:30`).
  final String departureTime;
  final String terminal;
  final double totalAmount;
  final String currency;
  final int passengersCount;
  final List<PassengerModel> passengers;
  final String paymentStatusRaw;

  const ReservationModel({
    required this.id,
    this.reservationIds = const <String>[],
    required this.code,
    required this.statusRaw,
    required this.originName,
    required this.destinationName,
    this.originId = 0,
    this.destinationId = 0,
    this.durationMinutes = 0,
    required this.departure,
    required this.departureTime,
    required this.terminal,
    required this.totalAmount,
    required this.currency,
    required this.passengersCount,
    required this.passengers,
    this.paymentStatusRaw = '',
  });

  // ── Estado normalizado ────────────────────────────────────────────
  ReservationStatus get status {
    final s = '${statusRaw.toLowerCase()} ${paymentStatusRaw.toLowerCase()}';
    if (s.contains('cancel') || s.contains('refund')) {
      return ReservationStatus.cancelled;
    }
    if (s.contains('reject') || s.contains('denied') || s.contains('fail') ||
        s.contains('expired')) {
      return ReservationStatus.rejected;
    }
    if (s.contains('confirm') ||
        s.contains('paid') ||
        s.contains('success') ||
        s.contains('approved') ||
        s.contains('complet')) {
      return ReservationStatus.confirmed;
    }
    if (s.contains('pend') ||
        s.contains('standby') ||
        s.contains('process') ||
        s.contains('hold')) {
      return ReservationStatus.pending;
    }
    return ReservationStatus.unknown;
  }

  String get statusLabel {
    switch (status) {
      case ReservationStatus.confirmed:
        return 'Confirmada';
      case ReservationStatus.pending:
        return 'Pendiente de pago';
      case ReservationStatus.cancelled:
        return 'Cancelada';
      case ReservationStatus.rejected:
        return 'Rechazada';
      case ReservationStatus.unknown:
        return statusRaw.isEmpty ? 'Estado desconocido' : statusRaw;
    }
  }

  String get routeLabel =>
      originName.isEmpty || destinationName.isEmpty
          ? (originName.isNotEmpty
              ? originName
              : (destinationName.isNotEmpty ? destinationName : 'Reserva'))
          : '$originName → $destinationName';

  /// Fecha y hora combinadas de salida.
  DateTime? get departureDateTime {
    if (departure == null) return null;
    return DateFormatter.combineWithTime(departure!, departureTime);
  }

  /// Si el viaje aún no ha salido.
  bool get isUpcoming {
    final dt = departureDateTime ?? departure;
    if (dt == null) return false;
    return dt.isAfter(DateTime.now());
  }

  /// Se puede pagar mientras esté pendiente y sea futura.
  bool get canPay => status == ReservationStatus.pending && isUpcoming;

  /// Se puede cancelar si está activa (pendiente o confirmada) y es futura.
  bool get canCancel =>
      (status == ReservationStatus.pending || status == ReservationStatus.confirmed) &&
      isUpcoming;

  factory ReservationModel.fromJson(Map<String, dynamic> j) {
    // ── Respuesta de CREAR: {data: {ReservationGroupId, ReservationIds}} ──
    final createData = JsonUtils.map(j, ['data']);
    final dynamic groupIdRaw = j['ReservationGroupId'] ??
        createData['ReservationGroupId'] ??
        j['id'] ??
        createData['id'];
    List<String> createdIds = _readReservationIds(createData.isNotEmpty ? createData : j);
    if (createdIds.isEmpty) {
      createdIds = _readReservationIds(j);
    }

    // ── Formato oficial (grupo de reservas) ──────────────────────────
    final group = createData.isNotEmpty && createData.containsKey('Reservations')
        ? createData
        : j;
    final reservations = JsonUtils.listMap(group, ['Reservations']);
    final firstReservation =
        reservations.isNotEmpty ? reservations.first : const <String, dynamic>{};
    final contractDay = JsonUtils.map(firstReservation, [
      'ContractSegmentPriceByDay',
      'contractSegmentPriceByDay',
    ]);

    // Lugares: primero el objeto directo de la reserva, luego el contrato.
    final placeOrigin = _firstMap(<Map<String, dynamic>>[
      JsonUtils.map(firstReservation, ['PlaceOrigin']),
      JsonUtils.map(contractDay, ['PlaceOrigin']),
      JsonUtils.map(j, ['origin', 'originTerminal']),
    ]);
    final placeDestination = _firstMap(<Map<String, dynamic>>[
      JsonUtils.map(firstReservation, ['PlaceDestination']),
      JsonUtils.map(contractDay, ['PlaceDestination']),
      JsonUtils.map(j, ['destination', 'destinationTerminal']),
    ]);

    // Pasajeros: los Members del grupo o los ReservationMembers de la
    // primera reserva (cada uno envuelve al pasajero en `Member`).
    // `passengers`/`passengers_list` cubren la caché offline y formatos
    // históricos.
    var passengers = <PassengerModel>[];
    final groupMembers =
        JsonUtils.listMap(group, ['Members', 'passengers', 'passengers_list']);
    if (groupMembers.isNotEmpty) {
      passengers =
          groupMembers.map(PassengerModel.fromJson).toList(growable: false);
    } else {
      final reservationMembers =
          JsonUtils.listMap(firstReservation, ['ReservationMembers']);
      for (final m in reservationMembers) {
        final inner = JsonUtils.map(m, ['Member']);
        passengers.add(PassengerModel.fromJson(
            inner.isNotEmpty ? inner : m));
      }
    }

    // Horarios: texto directo o segundos desde la medianoche.
    final depSeg = JsonUtils.integer(
        contractDay, ['departureTimeSeg', 'departure_time_seg']);
    final arrSeg = JsonUtils.integer(
        contractDay, ['arrivalTimeSeg', 'arrival_time_seg']);
    int durationMinutes = 0;
    if (depSeg > 0 && arrSeg > 0) {
      var diff = arrSeg - depSeg;
      if (diff < 0) diff += 86400;
      durationMinutes = diff ~/ 60;
    }
    if (durationMinutes == 0) {
      durationMinutes = JsonUtils.integer(
          j, ['duration', 'durationMinutes', 'duration_minutes', 'total_duration']);
    }

    var departureTime = JsonUtils.str(contractDay,
        ['departureTime', 'departure_time', 'hora_salida', 'hora', 'time']);
    if (departureTime.isEmpty) {
      departureTime = JsonUtils.str(
          group, ['departure_time', 'departureTime', 'hora_salida', 'hora', 'time']);
    }
    if (departureTime.isEmpty && depSeg > 0) {
      departureTime = _hhmmFromSeconds(depSeg);
    }
    final departureDate = JsonUtils.date(contractDay,
        ['departureDate', 'departure_date', 'day', 'date', 'fecha']);
    final fallbackDate = JsonUtils.date(j, [
      'departure_date',
      'travel_date',
      'date',
      'fecha',
      'departureDate',
      'trip_date',
    ]);

    // Importe: globalPrice del grupo o suma de las reservas.
    double totalAmount = JsonUtils.real(group, ['globalPrice', 'total_price']);
    if (totalAmount <= 0) {
      for (final r in reservations) {
        totalAmount += JsonUtils.real(r, ['price', 'amount', 'total']) +
            JsonUtils.real(r, ['priceBaggage']) +
            JsonUtils.real(r, ['priceSupplement']);
      }
    }
    if (totalAmount <= 0) {
      totalAmount = JsonUtils.real(
          j, ['total', 'amount', 'total_amount', 'total_price', 'price']);
    }

    final idsFromGroup = _readReservationIds(group);
    final reservationIds = createdIds.isNotEmpty
        ? createdIds
        : (idsFromGroup.isNotEmpty
            ? idsFromGroup
            : (firstReservation.isNotEmpty
                ? <String>[JsonUtils.str(firstReservation, ['id'])]
                : const <String>[]));

    final id = groupIdRaw?.toString() ?? '';
    final codeCandidates = <String>[
      JsonUtils.str(j, ['code', 'reservation_code', 'codigo', 'reference', 'booking_code']),
      if (createData.isNotEmpty)
        JsonUtils.str(createData, ['code', 'uuid', 'reference']),
      JsonUtils.str(group, ['code', 'uuid']),
    ];

    return ReservationModel(
      id: id,
      reservationIds: reservationIds
          .where((e) => e.isNotEmpty)
          .toList(growable: false),
      code: codeCandidates.firstWhere((c) => c.isNotEmpty, orElse: () => id),
      statusRaw: JsonUtils.str(group, ['status', 'state', 'estado']),
      originName: JsonUtils.localized(placeOrigin, ['name', 'nombre'])
          .isNotEmpty
          ? JsonUtils.localized(placeOrigin, ['name', 'nombre'])
          : JsonUtils.localized(j, ['origin_name', 'originName']),
      destinationName:
          JsonUtils.localized(placeDestination, ['name', 'nombre']).isNotEmpty
              ? JsonUtils.localized(placeDestination, ['name', 'nombre'])
              : JsonUtils.localized(j, ['destination_name', 'destinationName']),
      originId: JsonUtils.integer(placeOrigin, ['id', 'PlaceOriginId']) != 0
          ? JsonUtils.integer(placeOrigin, ['id'])
          : JsonUtils.integer(j, ['origin_id', 'originId', 'PlaceOriginId']),
      destinationId:
          JsonUtils.integer(placeDestination, ['id', 'PlaceDestinationId']) != 0
              ? JsonUtils.integer(placeDestination, ['id'])
              : JsonUtils.integer(j, [
                  'destination_id',
                  'destinationId',
                  'PlaceDestinationId'
                ]),
      durationMinutes: durationMinutes,
      departure: departureDate ?? fallbackDate,
      departureTime: departureTime,
      terminal: JsonUtils.localized(placeOrigin, ['address']).isNotEmpty
          ? JsonUtils.localized(placeOrigin, ['address'])
          : JsonUtils.str(
              j, ['terminal', 'origin_terminal', 'terminal_salida', 'boarding_point']),
      totalAmount: totalAmount,
      currency: JsonUtils.str(group, ['currency', 'moneda'],
          JsonUtils.str(j, ['currency', 'moneda'], 'CUP')),
      passengersCount: passengers.isNotEmpty
          ? passengers.length
          : JsonUtils.integer(
              group,
              ['passengers_count', 'passenger_count', 'count_passengers'],
              1),
      passengers: passengers,
      paymentStatusRaw: JsonUtils.str(
          group, ['payment_status', 'paymentStatus', 'Payment', 'payment']),
    );
  }

  /// Lee `ReservationIds` (lista de ids/números) de un mapa
  /// (también la variante de la caché offline `reservation_ids`).
  static List<String> _readReservationIds(Map<String, dynamic> j) {
    final raw = j['ReservationIds'] ??
        j['reservationIds'] ??
        j['reservation_ids'];
    if (raw is List) {
      return raw
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }
    if (raw is num || raw is String) {
      final s = raw.toString();
      if (s.isNotEmpty) return <String>[s];
    }
    return const <String>[];
  }

  /// Primer mapa no vacío de la lista.
  static Map<String, dynamic> _firstMap(List<Map<String, dynamic>> maps) {
    for (final m in maps) {
      if (m.isNotEmpty) return m;
    }
    return const <String, dynamic>{};
  }

  /// Convierte segundos desde la medianoche a `'HH:mm'` (75600 → "21:00").
  static String _hhmmFromSeconds(int seconds) {
    if (seconds <= 0) return '';
    final h = (seconds ~/ 3600) % 24;
    final m = (seconds % 3600) ~/ 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'reservation_ids': reservationIds,
        'code': code,
        'status': statusRaw,
        'origin_name': originName,
        'destination_name': destinationName,
        'origin_id': originId,
        'destination_id': destinationId,
        'duration': durationMinutes,
        'departure_date': departure?.toIso8601String(),
        'departure_time': departureTime,
        'terminal': terminal,
        'total': totalAmount,
        'currency': currency,
        'passengers_count': passengersCount,
        'passengers': passengers.map((p) => p.toJson()).toList(),
        'payment_status': paymentStatusRaw,
      };
}
