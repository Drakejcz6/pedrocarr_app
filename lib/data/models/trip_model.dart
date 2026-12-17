import '../../core/utils/date_formatter.dart';
import '../../core/utils/json_utils.dart';

/// Parada de una ruta (origen, intermedia o destino).
class TripStop {
  final int placeId;
  final String name;
  final String? arrivalTime; // "HH:mm" — null en el origen
  final String? departureTime; // "HH:mm" — null en el destino
  final int? stopDurationMin; // minutos de espera (intermedio)
  final double? distanceFromPrev; // km desde la parada anterior
  final bool isOrigin;
  final bool isDestination;
  final bool isOfficialStop;

  const TripStop({
    required this.placeId,
    required this.name,
    this.arrivalTime,
    this.departureTime,
    this.stopDurationMin,
    this.distanceFromPrev,
    this.isOrigin = false,
    this.isDestination = false,
    this.isOfficialStop = true,
  });
}

/// Resultado de búsqueda: un `ContractSegmentPriceByDay` del payload
/// oficial de `POST /search-front`.
///
/// Estructura real (verificada en vivo):
///
/// ```json
/// {
///   "id": 81961,                        // ContractSegmentPriceByDayId
///   "code": "6005",                     // código del viaje
///   "PlaceOriginId": 2, "PlaceDestinationId": 6,
///   "day": "2026-12-24",
///   "departureTime": "21:00:00",
///   "arrivalTime": "06:20:00",          // truncada al destino
///   "departureDate": "2026-12-24",
///   "arrivalDate": "2026-12-25",
///   "departureTimeSeg": 75600,
///   "arrivalTimeSeg": 109200,
///   "priceAdult": 18000, "priceChild": 9000, "priceBaby": 0,
///   "seatQuantity": 33, "occupiedSeats": 21, "occupiedSeatsExternal": 0,
///   "bagWeight": 23, "bagsLimit": 1, "freeBagsLimit": 1,
///   "distance": 552.2,
///   "PlaceOrigin": { "name": {"es": "LA HABANA"}, "id": 2 },
///   "PlaceDestination": { "name": {"es": "CAMAGUEY"}, "id": 6 },
///   "Schedules": [
///     { "Segment": { "PlaceOriginId": 2, "PlaceDestinationId": 60, "distance": 278 },
///       "departureTime": "21:00:00", "arrivalTime": "00:50:00", "duration": 13800 },
///     ...
///   ],
///   "PlacesIds": [
///     {"id": 60, "type": "official"}, {"id": 61, "type": "official"},
///     {"id": 5, "type": "official"}
///   ],
///   "ModelTransport": {
///     "name": {"es": "ZK6120"},
///     "amenities": [
///       {"es": "Aire Acondicionado"}, {"es": "Asientos reclinables"}
///     ]
///   }
/// }
/// ```
class TripModel {
  // ── Identificación ──────────────────────────────────────────────
  final String id;
  final int contractSegmentPriceByDayId;
  final String code;

  // ── Lugares ─────────────────────────────────────────────────────
  final int originId;
  final int destinationId;
  final String originName;
  final String destinationName;

  // ── Fechas y horarios ───────────────────────────────────────────
  final DateTime? departureDate;
  final DateTime? arrivalDate;
  final String departureTime;
  final String arrivalTime;
  final int departureTimeSeg;
  final int arrivalTimeSeg;
  final int durationMinutes;

  // ── Precios ─────────────────────────────────────────────────────
  final double price;
  final double priceAdult;
  final double priceChild;
  final double priceBaby;
  final String currency;

  // ── Asientos ────────────────────────────────────────────────────
  final int seatQuantity;
  final int occupiedSeats;
  final int occupiedSeatsExternal;
  final int seatsAvailable;

  // ── Equipaje ────────────────────────────────────────────────────
  final double bagWeight;
  final int bagsLimit;
  final int freeBagsLimit;

  // ── Ruta y transporte ───────────────────────────────────────────
  final double distance;
  final String busType;
  final List<String> amenities;
  final List<TripStop> stops;
  final String terminal;

  // ── Raw para compat ─────────────────────────────────────────────
  final Map<String, dynamic> placeOriginRaw;
  final Map<String, dynamic> placeDestinationRaw;
  final String dayRaw;

  const TripModel({
    required this.id,
    required this.contractSegmentPriceByDayId,
    this.code = '',
    required this.originId,
    required this.destinationId,
    required this.originName,
    required this.destinationName,
    this.departureDate,
    this.arrivalDate,
    this.departureTime = '',
    this.arrivalTime = '',
    this.departureTimeSeg = 0,
    this.arrivalTimeSeg = 0,
    this.durationMinutes = 0,
    required this.price,
    this.priceAdult = 0,
    this.priceChild = 0,
    this.priceBaby = 0,
    this.currency = 'CUP',
    this.seatQuantity = 0,
    this.occupiedSeats = 0,
    this.occupiedSeatsExternal = 0,
    this.seatsAvailable = 0,
    this.bagWeight = 0,
    this.bagsLimit = 0,
    this.freeBagsLimit = 0,
    this.distance = 0,
    this.busType = '',
    this.amenities = const <String>[],
    this.stops = const <TripStop>[],
    this.terminal = '',
    this.placeOriginRaw = const <String, dynamic>{},
    this.placeDestinationRaw = const <String, dynamic>{},
    this.dayRaw = '',
  });

  // ── Getters compat con código existente ─────────────────────────

  String get routeLabel => '$originName → $destinationName';

  String get durationLabel {
    if (durationMinutes <= 0) return '—';
    final h = durationMinutes ~/ 60;
    final m = durationMinutes % 60;
    if (h <= 0) return '$m min';
    return m == 0 ? '$h h' : '$h h $m min';
  }

  double get totalPrice => price;
  double totalPriceFor(int passengers) => price * passengers;

  /// Total del grupo con su composición real: [adults] a precio de
  /// adulto ([price]) y [children] a precio de niño.
  ///
  /// La conversión de moneda (`withConvertedPrice`) solo ajusta [price]
  /// (el precio adulto), así que el precio por niño se deriva con el
  /// ratio `priceChild/priceAdult` de la API, que es independiente de
  /// la moneda. Si el viaje no define `priceChild`, el niño paga precio
  /// de adulto (mismo criterio del backend).
  double totalPriceForGroup(int adults, int children) {
    final childSeat = (priceChild > 0 && priceAdult > 0)
        ? price * (priceChild / priceAdult)
        : price;
    return (price * adults) + (childSeat * children);
  }

  bool get hasSeats => seatsAvailable > 0;
  bool get isLowSeats => seatsAvailable > 0 && seatsAvailable < 10;
  bool get isSoldOut => seatsAvailable == 0;

  DateTime? get departureDateTime {
    if (departureDate == null) return null;
    return DateFormatter.combineWithTime(departureDate!, departureTime);
  }

  /// ¿Llega al día siguiente? (`arrivalTimeSeg > 86400` o hora menor).
  bool get arrivesNextDay {
    if (arrivalTimeSeg > 86400) return true;
    if (departureTime.isEmpty || arrivalTime.isEmpty) return false;
    final depH = int.tryParse(departureTime.split(':').first) ?? 0;
    final arrH = int.tryParse(arrivalTime.split(':').first) ?? 0;
    return arrH < depH;
  }

  /// Número de paradas intermedias oficiales (excluye origen y destino).
  int get stopsCount =>
      stops.where((s) => !s.isOrigin && !s.isDestination).length;

  TripModel withConvertedPrice(double newPrice, String newCurrency) =>
      TripModel(
        id: id,
        contractSegmentPriceByDayId: contractSegmentPriceByDayId,
        code: code,
        originId: originId,
        destinationId: destinationId,
        originName: originName,
        destinationName: destinationName,
        departureDate: departureDate,
        arrivalDate: arrivalDate,
        departureTime: departureTime,
        arrivalTime: arrivalTime,
        departureTimeSeg: departureTimeSeg,
        arrivalTimeSeg: arrivalTimeSeg,
        durationMinutes: durationMinutes,
        price: newPrice,
        priceAdult: priceAdult,
        priceChild: priceChild,
        priceBaby: priceBaby,
        currency: newCurrency,
        seatQuantity: seatQuantity,
        occupiedSeats: occupiedSeats,
        occupiedSeatsExternal: occupiedSeatsExternal,
        seatsAvailable: seatsAvailable,
        bagWeight: bagWeight,
        bagsLimit: bagsLimit,
        freeBagsLimit: freeBagsLimit,
        distance: distance,
        busType: busType,
        amenities: amenities,
        stops: stops,
        terminal: terminal,
        placeOriginRaw: placeOriginRaw,
        placeDestinationRaw: placeDestinationRaw,
        dayRaw: dayRaw,
      );

  // ── Parsing ────────────────────────────────────────────────────

  factory TripModel.fromJson(Map<String, dynamic> j,
      {String currency = 'CUP'}) {
    final idAsInt = JsonUtils.integer(j, ['id']);
    final explicitId = JsonUtils.integer(j, [
      'ContractSegmentPriceByDayId',
      'contractSegmentPriceByDayId',
    ]);
    final int contractId = explicitId != 0 ? explicitId : idAsInt;
    final code = JsonUtils.str(j, ['code']);

    final placeOrigin = JsonUtils.map(j, ['PlaceOrigin']);
    final placeDestination = JsonUtils.map(j, ['PlaceDestination']);

    final originId =
        JsonUtils.integer(j, ['PlaceOriginId', 'origin_id', 'originId']);
    final destId = JsonUtils.integer(
        j, ['PlaceDestinationId', 'destination_id', 'destinationId']);

    final originName = _localizedText(placeOrigin, ['name']);
    final destinationName = _localizedText(placeDestination, ['name']);

    final departureDate = JsonUtils.date(j, ['departureDate', 'day']);
    final arrivalDate = JsonUtils.date(j, ['arrivalDate']);

    final depSeg = JsonUtils.integer(j, ['departureTimeSeg']);
    final arrSeg = JsonUtils.integer(j, ['arrivalTimeSeg']);

    var departureTimeText = _hhmm(JsonUtils.str(j, ['departureTime']));
    if (departureTimeText.isEmpty && depSeg > 0) {
      departureTimeText = _hhmmFromSeconds(depSeg);
    }
    var arrivalTimeText = _hhmm(JsonUtils.str(j, ['arrivalTime']));
    if (arrivalTimeText.isEmpty && arrSeg > 0) {
      arrivalTimeText = _hhmmFromSeconds(arrSeg % 86400);
    }

    int durationMinutes = 0;
    if (depSeg > 0 && arrSeg > 0) {
      var diff = arrSeg - depSeg;
      if (diff < 0) diff += 86400;
      durationMinutes = diff ~/ 60;
    }

    final priceAdult = JsonUtils.real(j, ['priceAdult']);
    final priceChild = JsonUtils.real(j, ['priceChild']);
    final priceBaby = JsonUtils.real(j, ['priceBaby']);
    final priceFallback =
        JsonUtils.real(j, ['finalPrice', 'price', 'originalPrice']);
    final finalPriceAdult = priceAdult > 0 ? priceAdult : priceFallback;

    final seatQuantity = JsonUtils.integer(j, ['seatQuantity']);
    final occupiedSeats = JsonUtils.integer(j, ['occupiedSeats']);
    final occupiedSeatsExternal =
        JsonUtils.integer(j, ['occupiedSeatsExternal']);
    final seatsAvailable = seatQuantity > 0
        ? (seatQuantity - occupiedSeats - occupiedSeatsExternal)
            .clamp(0, seatQuantity)
        : 0;

    final bagWeight = JsonUtils.real(j, ['bagWeight']);
    final bagsLimit = JsonUtils.integer(j, ['bagsLimit']);
    final freeBagsLimit = JsonUtils.integer(j, ['freeBagsLimit']);

    final modelTransport = JsonUtils.map(j, ['ModelTransport']);
    final busType = _localizedText(modelTransport, ['name']);
    final amenities = _readAmenities(modelTransport);

    final distance = JsonUtils.real(j, ['distance']);

    final schedules = JsonUtils.listMap(j, ['Schedules']);
    final placesIds = JsonUtils.listMap(j, ['PlacesIds']);
    final placesMap = _buildPlacesMap(j, placesIds);

    // ── Stops ────────────────────────────────────────────────────
    // Respuesta en vivo: `Schedules` presente → reconstruir stops.
    // Caché offline (toJson→fromJson): `Schedules` ausente pero
    // `stops` pre-computados presentes → leerlos directamente.
    // Sin este fallback, los viajes cargados desde OfflineCache
    // perderían el timeline de paradas.
    final List<TripStop> stops;
    if (schedules.isNotEmpty) {
      stops = _buildStops(schedules, placesMap, originId, destId);
    } else {
      stops = _readStops(j);
    }

    final terminal = _localizedText(placeOrigin, ['address']);

    return TripModel(
      id: contractId.toString(),
      contractSegmentPriceByDayId: contractId,
      code: code,
      originId: originId,
      destinationId: destId,
      originName: originName,
      destinationName: destinationName,
      departureDate: departureDate,
      arrivalDate: arrivalDate,
      departureTime: departureTimeText,
      arrivalTime: arrivalTimeText,
      departureTimeSeg: depSeg,
      arrivalTimeSeg: arrSeg,
      durationMinutes: durationMinutes,
      price: finalPriceAdult,
      priceAdult: priceAdult,
      priceChild: priceChild,
      priceBaby: priceBaby,
      currency: JsonUtils.str(j, ['currency'], currency),
      seatQuantity: seatQuantity,
      occupiedSeats: occupiedSeats,
      occupiedSeatsExternal: occupiedSeatsExternal,
      seatsAvailable: seatsAvailable,
      bagWeight: bagWeight,
      bagsLimit: bagsLimit,
      freeBagsLimit: freeBagsLimit,
      distance: distance,
      busType: busType,
      amenities: amenities,
      stops: stops,
      terminal: terminal,
      placeOriginRaw: placeOrigin,
      placeDestinationRaw: placeDestination,
      dayRaw: JsonUtils.str(j, ['day', 'departureDate']),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────

  static String _localizedText(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v is Map) {
        final es = v['es']?.toString() ?? '';
        if (es.isNotEmpty) return es;
        final en = v['en']?.toString() ?? '';
        if (en.isNotEmpty) return en;
      } else if (v is String && v.isNotEmpty) {
        return v;
      }
    }
    return '';
  }

  static List<String> _readAmenities(Map<String, dynamic> modelTransport) {
    final raw = modelTransport['amenities'];
    if (raw is! List) return const <String>[];
    final out = <String>[];
    for (final item in raw) {
      if (item is Map) {
        final es = item['es']?.toString() ?? '';
        if (es.isNotEmpty) {
          out.add(es);
          continue;
        }
        final en = item['en']?.toString() ?? '';
        if (en.isNotEmpty) out.add(en);
      } else if (item is String && item.isNotEmpty) {
        out.add(item);
      }
    }
    return List<String>.unmodifiable(out);
  }

  /// Lee los `stops` pre-computados por `toJson()` (caché offline).
  ///
  /// Forma esperada (ver `toJson`):
  /// ```json
  /// "stops": [
  ///   {
  ///     "placeId": 2, "name": "LA HABANA",
  ///     "arrivalTime": null, "departureTime": "21:00",
  ///     "stopDurationMin": null, "distanceFromPrev": null,
  ///     "isOrigin": true, "isDestination": false,
  ///     "isOfficialStop": true
  ///   },
  ///   ...
  /// ]
  /// ```
  static List<TripStop> _readStops(Map<String, dynamic> j) {
    final raw = j['stops'];
    if (raw is! List) return const <TripStop>[];
    final out = <TripStop>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final m = Map<String, dynamic>.from(item);
      final durRaw = m['stopDurationMin'];
      final distRaw = m['distanceFromPrev'];
      out.add(TripStop(
        placeId: JsonUtils.integer(m, ['placeId']),
        name: m['name']?.toString() ?? '',
        arrivalTime: m['arrivalTime']?.toString(),
        departureTime: m['departureTime']?.toString(),
        stopDurationMin: durRaw is num ? durRaw.toInt() : null,
        distanceFromPrev: distRaw is num ? distRaw.toDouble() : null,
        isOrigin: m['isOrigin'] == true,
        isDestination: m['isDestination'] == true,
        isOfficialStop: m['isOfficialStop'] == true,
      ));
    }
    return List<TripStop>.unmodifiable(out);
  }

  static Map<int, String> _buildPlacesMap(
    Map<String, dynamic> j,
    List<Map<String, dynamic>> placesIds,
  ) {
    final out = <int, String>{};

    final places = JsonUtils.listMap(j, ['Places']);
    for (final p in places) {
      final id = JsonUtils.integer(p, ['id']);
      if (id != 0) out[id] = _localizedText(p, ['name']);
    }

    final placeOrigin = JsonUtils.map(j, ['PlaceOrigin']);
    final placeDest = JsonUtils.map(j, ['PlaceDestination']);
    final oId = JsonUtils.integer(placeOrigin, ['id']);
    final dId = JsonUtils.integer(placeDest, ['id']);
    if (oId != 0) out[oId] = _localizedText(placeOrigin, ['name']);
    if (dId != 0) out[dId] = _localizedText(placeDest, ['name']);

    for (final p in placesIds) {
      final id = JsonUtils.integer(p, ['id', 'PlaceId']);
      if (id != 0 && !out.containsKey(id)) {
        out[id] = _localizedText(p, ['name']);
      }
    }

    return out;
  }

  static List<TripStop> _buildStops(
    List<Map<String, dynamic>> schedules,
    Map<int, String> placesMap,
    int originId,
    int destinationId,
  ) {
    if (schedules.isEmpty) return const <TripStop>[];

    // Recolectar paradas únicas en orden
    final orderedPlaceIds = <int>[];
    for (final s in schedules) {
      final seg = JsonUtils.map(s, ['Segment']);
      final o = JsonUtils.integer(seg, ['PlaceOriginId']);
      final d = JsonUtils.integer(seg, ['PlaceDestinationId']);
      if (o != 0 && !orderedPlaceIds.contains(o)) orderedPlaceIds.add(o);
      if (d != 0 && !orderedPlaceIds.contains(d)) orderedPlaceIds.add(d);
    }

    final stops = <TripStop>[];
    for (final pid in orderedPlaceIds) {
      Map<String, dynamic>? outSchedule;
      for (final s in schedules) {
        final seg = JsonUtils.map(s, ['Segment']);
        if (JsonUtils.integer(seg, ['PlaceOriginId']) == pid) {
          outSchedule = s;
          break;
        }
      }

      Map<String, dynamic>? inSchedule;
      for (final s in schedules) {
        final seg = JsonUtils.map(s, ['Segment']);
        if (JsonUtils.integer(seg, ['PlaceDestinationId']) == pid) {
          inSchedule = s;
          break;
        }
      }

      final isOrigin = pid == originId;
      final isDestination = pid == destinationId;

      double? distFromPrev;
      if (inSchedule != null) {
        final seg = JsonUtils.map(inSchedule, ['Segment']);
        final d = JsonUtils.real(seg, ['distance']);
        if (d > 0) distFromPrev = d;
      }

      final arrivalTime = isOrigin
          ? null
          : _hhmm(JsonUtils.str(inSchedule ?? const {}, ['arrivalTime']));
      final departureTime = isDestination
          ? null
          : _hhmm(JsonUtils.str(outSchedule ?? const {}, ['departureTime']));

      int? stopDurationMin;
      if (!isOrigin &&
          !isDestination &&
          inSchedule != null &&
          outSchedule != null) {
        final arrSeg = _segFromTime(JsonUtils.str(inSchedule, ['arrivalTime']));
        final depSeg =
            _segFromTime(JsonUtils.str(outSchedule, ['departureTime']));
        if (arrSeg > 0 && depSeg > 0) {
          var diff = depSeg - arrSeg;
          if (diff < 0) diff += 86400;
          stopDurationMin = diff ~/ 60;
        }
      }

      stops.add(TripStop(
        placeId: pid,
        name: placesMap[pid] ?? '—',
        arrivalTime:
            (arrivalTime == null || arrivalTime.isEmpty) ? null : arrivalTime,
        departureTime: (departureTime == null || departureTime.isEmpty)
            ? null
            : departureTime,
        stopDurationMin: stopDurationMin,
        distanceFromPrev: distFromPrev,
        isOrigin: isOrigin,
        isDestination: isDestination,
      ));
    }

    return List<TripStop>.unmodifiable(stops);
  }

  static String _hhmm(String raw) {
    if (raw.isEmpty) return '';
    final parts = raw.split(':');
    if (parts.length < 2) return raw;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return raw;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  static String _hhmmFromSeconds(int seconds) {
    if (seconds <= 0) return '';
    final h = (seconds ~/ 3600) % 24;
    final m = (seconds % 3600) ~/ 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  static int _segFromTime(String time) {
    if (time.isEmpty) return 0;
    final parts = time.split(':');
    if (parts.length < 2) return 0;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    return h * 3600 + m * 60;
  }

  // ── Serialización (para caché offline) ──────────────────────────

  Map<String, dynamic> toJson() => {
        'id': contractSegmentPriceByDayId,
        'ContractSegmentPriceByDayId': contractSegmentPriceByDayId,
        'code': code,
        'PlaceOriginId': originId,
        'PlaceDestinationId': destinationId,
        'origin_name': originName,
        'destination_name': destinationName,
        'departureDate': departureDate?.toIso8601String(),
        'arrivalDate': arrivalDate?.toIso8601String(),
        'departureTime': departureTime,
        'arrivalTime': arrivalTime,
        'departureTimeSeg': departureTimeSeg,
        'arrivalTimeSeg': arrivalTimeSeg,
        'duration': durationMinutes,
        'price': price,
        'priceAdult': priceAdult,
        'priceChild': priceChild,
        'priceBaby': priceBaby,
        'currency': currency,
        'seatQuantity': seatQuantity,
        'occupiedSeats': occupiedSeats,
        'occupiedSeatsExternal': occupiedSeatsExternal,
        'seatsAvailable': seatsAvailable,
        'bagWeight': bagWeight,
        'bagsLimit': bagsLimit,
        'freeBagsLimit': freeBagsLimit,
        'distance': distance,
        'busType': busType,
        'amenities': amenities,
        'stops': stops
            .map((s) => {
                  'placeId': s.placeId,
                  'name': s.name,
                  'arrivalTime': s.arrivalTime,
                  'departureTime': s.departureTime,
                  'stopDurationMin': s.stopDurationMin,
                  'distanceFromPrev': s.distanceFromPrev,
                  'isOrigin': s.isOrigin,
                  'isDestination': s.isDestination,
                  'isOfficialStop': s.isOfficialStop,
                })
            .toList(),
        'terminal': terminal,
      };
}