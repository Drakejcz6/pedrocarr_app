import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/location/geo_utils.dart';
import '../../core/location/gps_service.dart';
import '../../core/permissions/permission_service.dart';
import '../../data/models/reservation_model.dart';
import '../../data/models/route_point_model.dart';
import '../../data/tracking/trip_stop_catalog.dart';

/// Fase del viaje según el reloj y el itinerario.
enum TrackingPhase { scheduleUnknown, waiting, boarding, enRoute, arrived }

/// Estado de la pantalla de seguimiento en tiempo real.
///
/// Fusiona tres fuentes:
///  1. **Itinerario de la reserva** → ruta vial (origen, paradas
///     probables, destino) resuelta por `TripStopCatalog`.
///  2. **GPS del usuario en vivo** (`GpsService.positionStream`):
///     posición, precisión y velocidad reales.
///  3. **Reloj** → posición *estimada* del bus sobre la ruta, según la
///     hora de salida y la duración (oficial o estimada).
///
/// La API de PEDROCARR no expone el GPS real del bus ni el manifiesto
/// de paradas, por lo que la posición del bus es una estimación sobre
/// el itinerario (la UI siempre lo señala); la ubicación del usuario
/// sí es en tiempo real.
///
/// **Velocidades en tiempo real**: la velocidad del bus se calcula con
/// la misma técnica que usa un receptor GPS — distancia recorrida
/// entre muestras dividida por el tiempo transcurrido (Δkm/Δt),
/// suavizada con una media móvil exponencial. La del usuario proviene
/// del chip GPS del dispositivo (y como respaldo se calcula igual,
/// por deltas de posición).
class TrackingProvider extends ChangeNotifier {
  TrackingProvider({required ReservationModel reservation})
      : reservation = reservation {
    _route = TripStopCatalog.buildRoute(reservation: reservation);
    _lastTickAt = DateTime.now();
    _startGps();
    // Tic de reloj (1 s): mueve la posición estimada del bus, calcula
    // su velocidad en tiempo real y refresca el countdown.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _updateClock());
    _updateClock();
  }

  final ReservationModel reservation;

  // ── Ruta ─────────────────────────────────────────────────────────
  TrackingRouteModel? _route;
  TrackingRouteModel? get route => _route;

  // ── GPS del usuario (tiempo real) ────────────────────────────────
  GeoPoint? _userPoint;
  GeoPoint? get userPoint => _userPoint;

  /// Resultado del permiso de ubicación cuando no se pudo obtener la
  /// posición (denegado, denegado permanentemente o GPS apagado).
  PermissionOutcome? _permissionIssue;
  PermissionOutcome? get permissionIssue => _permissionIssue;

  /// `true` mientras se espera la primera lectura GPS.
  bool _locating = false;
  bool get locating => _locating;

  /// Velocidad del usuario en km/h, derivada del GPS en tiempo real
  /// (la que reporta el chip si está disponible; si no, calculada por
  /// deltas de posición, igual que la del bus). Suavizada con EMA.
  double? _userSpeedKmh;
  double? get userSpeedKmh => _userSpeedKmh;

  GeoPoint? _lastUserFix;
  DateTime? _lastUserFixAt;

  StreamSubscription<GeoPoint>? _gpsSub;

  // ── Reloj / bus (estimación) ─────────────────────────────────────
  TrackingPhase _phase = TrackingPhase.scheduleUnknown;
  TrackingPhase get phase => _phase;

  /// Km estimados recorridos por el bus sobre la ruta vial.
  double _busKm = 0;
  double get busKm => _busKm;

  /// Coordenada estimada del bus sobre la ruta.
  GeoPoint? _busPoint;
  GeoPoint? get busPoint => _busPoint;

  /// Velocidad del bus en km/h, calculada en tiempo real a partir de
  /// los deltas de posición estimada (Δkm/Δt, como un GPS), suavizada
  /// con una media móvil exponencial. `null` hasta la primera muestra.
  double? _busSpeedKmh;
  double? get busSpeedKmh => _busSpeedKmh;

  /// Rumbo del bus sobre la ruta en radianes (0 = norte, sentido
  /// horario); se usa para rotar el marcador del mapa.
  double _busHeadingRad = 0;
  double get busHeadingRad => _busHeadingRad;

  DateTime _now = DateTime.now();
  DateTime get now => _now;

  // ── Derivados (usuario ↔ ruta) ───────────────────────────────────
  /// Distancia recta del usuario a la terminal de salida (km).
  double? _distanceToOriginKm;
  double? get distanceToOriginKm => _distanceToOriginKm;

  /// Distancia vial entre la posición estimada del bus y la proyección
  /// del usuario sobre la ruta (km) — solo si el usuario va en la ruta.
  double? _busToUserKm;
  double? get busToUserKm => _busToUserKm;

  /// Parada más cercana al usuario: `(punto, distancia km)`.
  (RoutePointModel, double)? _nearestStop;
  (RoutePointModel, double)? get nearestStop => _nearestStop;

  /// `true` si la proyección del usuario cae sobre la ruta vial
  /// (a menos de 2,5 km de la carretera).
  bool _userOnRoute = false;
  bool get userOnRoute => _userOnRoute;

  /// Km de ruta recorridos por la proyección del usuario.
  double _userAlongKm = 0;
  double get userAlongKm => _userAlongKm;

  Timer? _tick;
  DateTime _lastTickAt = DateTime.now();
  double _lastBusKm = 0;

  // ── Etiquetas y métricas para la UI ───────────────────────────────

  String get phaseLabel {
    switch (_phase) {
      case TrackingPhase.waiting:
        return 'Por salir';
      case TrackingPhase.boarding:
        return 'Abordando';
      case TrackingPhase.enRoute:
        return 'En ruta';
      case TrackingPhase.arrived:
        return 'Llegó a destino';
      case TrackingPhase.scheduleUnknown:
        return 'Sin horario';
    }
  }

  /// Texto del estado del bus: countdown antes de salir o tiempo de
  /// viaje transcurrido.
  String get phaseDetailLabel {
    final route = _route;
    if (route == null) return 'Sin itinerario para este trayecto.';

    switch (_phase) {
      case TrackingPhase.waiting:
      case TrackingPhase.boarding:
        final mins = route.departure.difference(_now).inMinutes;
        return 'Sale en ${GeoUtils.formatMinutes(mins)}';
      case TrackingPhase.enRoute:
        final elapsed = _now.difference(route.departure).inMinutes;
        return 'En viaje hace ${GeoUtils.formatMinutes(elapsed)}';
      case TrackingPhase.arrived:
        return 'Viaje finalizado';
      case TrackingPhase.scheduleUnknown:
        return 'Horario no disponible';
    }
  }

  // ── Métricas del trayecto (mapa + bottom sheet) ───────────────────

  /// Km de ruta que faltan hasta el destino (0 si no hay ruta).
  double get remainingKm {
    final route = _route;
    if (route == null) return 0;
    return math.max(0, route.totalKm - _busKm);
  }

  /// Minutos que faltan hasta la llegada estimada (0 al llegar o sin
  /// horario).
  int get remainingMinutes {
    final route = _route;
    if (route == null) return 0;
    switch (_phase) {
      case TrackingPhase.enRoute:
        return math.max(0, route.arrivalEstimated.difference(_now).inMinutes);
      case TrackingPhase.waiting:
      case TrackingPhase.boarding:
        return math.max(0, route.arrivalEstimated.difference(_now).inMinutes);
      case TrackingPhase.arrived:
      case TrackingPhase.scheduleUnknown:
        return 0;
    }
  }

  /// Progreso del bus sobre la ruta en porcentaje (0–100).
  int get progressPercent {
    final route = _route;
    if (route == null || route.totalKm <= 0) return 0;
    return ((_busKm / route.totalKm) * 100).round().clamp(0, 100).toInt();
  }

  /// Hora de llegada estimada (`04:10`; `~04:10` si los horarios son
  /// estimados). Cadena vacía sin ruta.
  String get arrivalTimeLabel {
    final route = _route;
    if (route == null) return '';
    final h = route.arrivalEstimated.hour.toString().padLeft(2, '0');
    final m = route.arrivalEstimated.minute.toString().padLeft(2, '0');
    return '${route.timesEstimated ? '~' : ''}$h:$m';
  }

  /// Countdown compacto para el encabezado: «En 42 min»,
  /// «Llegada en 2 h 05 min», «Viaje finalizado»…
  String get etaRemainingLabel {
    final route = _route;
    if (route == null) return 'Sin itinerario';
    switch (_phase) {
      case TrackingPhase.waiting:
      case TrackingPhase.boarding:
        return 'Sale en ${GeoUtils.formatMinutes(
            route.departure.difference(_now).inMinutes)}';
      case TrackingPhase.enRoute:
        return 'En ${GeoUtils.formatMinutes(remainingMinutes)}';
      case TrackingPhase.arrived:
        return 'Viaje finalizado';
      case TrackingPhase.scheduleUnknown:
        return 'Horario no disponible';
    }
  }

  /// Próxima parada del bus: `(punto, km que faltan)`, o `null` si el
  /// bus aún no ha salido, ya llegó o no hay ruta.
  (RoutePointModel, double)? get busNextPoint {
    final route = _route;
    if (route == null || _phase != TrackingPhase.enRoute) return null;
    for (var i = 0; i < route.points.length; i++) {
      final cum = route.cumulativeKm[i];
      if (_busKm < cum) {
        return (route.points[i], cum - _busKm);
      }
    }
    return (route.points.last, 0.0);
  }

  // ── Ciclo de vida ─────────────────────────────────────────────────

  @override
  void dispose() {
    _disposed = true;
    _tick?.cancel();
    _gpsSub?.cancel();
    super.dispose();
  }

  /// Reintenta obtener la ubicación (tras denegar el permiso o
  /// encender el GPS). Llamado desde la UI.
  Future<void> retryLocation() async {
    _permissionIssue = null;
    _locating = true;
    notifyListeners();
    await _startGps();
  }

  // ── Internos ──────────────────────────────────────────────────────

  /// Pide la primera posición (con permiso) y luego engancha el stream
  /// continuo para el seguimiento en vivo.
  Future<void> _startGps() async {
    _locating = true;
    notifyListeners();

    final (point, outcome) = await GpsService.instance.getCurrentLocation();
    if (_disposed) return;

    if (point == null) {
      _locating = false;
      if (outcome != PermissionOutcome.granted) {
        _permissionIssue = outcome;
      }
      notifyListeners();
      return;
    }

    _userPoint = point;
    _lastUserFix = point;
    _lastUserFixAt = DateTime.now();
    _locating = false;
    _recomputeUserDerivatives();
    notifyListeners();

    await _gpsSub?.cancel();
    _gpsSub = GpsService.instance.positionStream().listen(
      (p) {
        if (_disposed) return;
        _userPoint = p;
        _updateUserSpeed(p);
        _recomputeUserDerivatives();
        notifyListeners();
      },
      onError: (_) {
        // El stream falla silenciosamente (GPS apagado en medio de la
        // sesión): conservamos la última posición conocida.
        if (_disposed) return;
        _locating = false;
        notifyListeners();
      },
    );
  }

  /// Velocidad del usuario en tiempo real: usa la que reporta el chip
  /// GPS si es válida; si no, la calcula por deltas de posición
  /// (Δkm/Δt), como un receptor GPS clásico. Suavizado EMA.
  void _updateUserSpeed(GeoPoint p) {
    final reported = p.speedKmh;
    final last = _lastUserFix;
    final lastAt = _lastUserFixAt;
    final now = DateTime.now();

    double? sample;
    if (reported != null && reported > 0 && reported < 300) {
      sample = reported;
    } else if (last != null && lastAt != null) {
      final dtH = now.difference(lastAt).inMilliseconds / 3600000.0;
      if (dtH > 0) {
        final km = GeoUtils.haversineKm(last, p);
        final v = km / dtH;
        if (v >= 0 && v < 300) sample = v;
      }
    }

    if (sample != null) {
      _userSpeedKmh = _userSpeedKmh == null
          ? sample
          : _userSpeedKmh! * 0.6 + sample * 0.4;
    }
    _lastUserFix = p;
    _lastUserFixAt = now;
  }

  /// Tic del reloj: fase del viaje, posición estimada del bus,
  /// velocidad en tiempo real y rumbo.
  void _updateClock() {
    _now = DateTime.now();
    final route = _route;
    // Sin hora de salida conocida (`08:30`) la estimación del bus no
    // tiene sentido: no se puede calcular desde medianoche.
    final hasSchedule = reservation.departureTime.contains(':');
    if (route == null || !hasSchedule) {
      _phase = TrackingPhase.scheduleUnknown;
      _busKm = 0;
      _busPoint = route?.points.first.geo;
      _busSpeedKmh = 0;
      notifyListeners();
      return;
    }

    final departure = route.departure;
    final arrival = route.arrivalEstimated;
    final totalKm = route.totalKm;

    if (_now.isBefore(departure)) {
      final minsToDeparture = departure.difference(_now).inMinutes;
      _phase = minsToDeparture <= 30
          ? TrackingPhase.boarding
          : TrackingPhase.waiting;
      _busKm = 0;
      _busPoint = route.points.first.geo;
    } else if (_now.isBefore(arrival)) {
      _phase = TrackingPhase.enRoute;
      final elapsed = _now.difference(departure).inMinutes;
      final total = route.totalMinutes;
      _busKm = total <= 0
          ? 0.0
          : (totalKm * elapsed / total).clamp(0.0, totalKm).toDouble();
      _busPoint = route.pointAtKm(_busKm);
    } else {
      _phase = TrackingPhase.arrived;
      _busKm = totalKm;
      _busPoint = route.points.last.geo;
    }

    _updateBusSpeedAndHeading();
    _recomputeUserDerivatives();
    notifyListeners();
  }

  /// Velocidad y rumbo del bus **en tiempo real**: la velocidad se
  /// calcula igual que en un GPS — Δdistancia/Δtiempo entre tics de
  /// reloj, con suavizado exponencial para evitar saltos; el rumbo sale
  /// de la dirección del tramo de ruta bajo el bus.
  void _updateBusSpeedAndHeading() {
    final route = _route;
    final now = DateTime.now();
    final dtH = now.difference(_lastTickAt).inMilliseconds / 3600000.0;

    if (_phase == TrackingPhase.enRoute && dtH > 0) {
      final instantaneous = (_busKm - _lastBusKm) / dtH;
      // Se descartan muestras imposibles (reloj hacia atrás, saltos
      // > 150 km/h) para que la EMA no se contamine.
      if (instantaneous >= 0 && instantaneous <= 150) {
        _busSpeedKmh = _busSpeedKmh == null || _busSpeedKmh! <= 0
            ? instantaneous
            : _busSpeedKmh! * 0.65 + instantaneous * 0.35;
      }
    } else {
      // Detenido en la terminal o viaje terminado.
      _busSpeedKmh = 0;
    }

    // Rumbo: dirección del tramo de ruta alrededor de la posición
    // actual del bus (muestra atrás → muestra adelante).
    if (route != null && route.points.length >= 2) {
      final back = route.pointAtKm((_busKm - 0.6).clamp(0.0, route.totalKm));
      final ahead = route.pointAtKm((_busKm + 0.6).clamp(0.0, route.totalKm));
      if (back != null && ahead != null) {
        final cosLat = math.cos(back.latitude * math.pi / 180);
        final dxKm = (ahead.longitude - back.longitude) * 111.32 * cosLat;
        final dyKm = (ahead.latitude - back.latitude) * 110.57;
        if (dxKm != 0 || dyKm != 0) {
          _busHeadingRad = math.atan2(dxKm, dyKm);
        }
      }
    }

    _lastBusKm = _busKm;
    _lastTickAt = now;
  }

  /// Recalcula los valores que dependen de la posición del usuario
  /// (distancia a la terminal, parada más cercana, proyección sobre la
  /// ruta y distancia al bus).
  void _recomputeUserDerivatives() {
    final route = _route;
    final user = _userPoint;
    if (route == null || user == null) return;

    final origin = route.points.first;
    _distanceToOriginKm = GeoUtils.haversineKm(user, origin.geo);

    final (alongKm, crossKm) = route.projectOnRoad(user);
    _userAlongKm = alongKm;
    _userOnRoute = crossKm <= 2.5 && alongKm > 1 && alongKm < route.totalKm - 1;

    _busToUserKm = _userOnRoute ? (_busKm - alongKm).abs() : null;

    _nearestStop = route.nearestPoint(user);
  }

  // Guardia para callbacks async que llegan tras dispose (la primera
  // lectura GPS puede completarse mientras la pantalla se cierra).
  bool _disposed = false;

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }
}
