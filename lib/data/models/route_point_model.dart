import 'dart:math' as math;

import '../../core/location/geo_utils.dart';
import '../models/geo_point.dart';

/// Tipo de punto dentro de la ruta del bus.
enum RoutePointKind { origin, stop, destination }

/// Un punto del trayecto: terminal de origen, parada intermedia o destino.
///
/// Las paradas intermedias que infiere la app a partir del grafo vial se
/// marcan con [estimated] = `true` (la API no publica el manifiesto de
/// paradas por viaje; ver `TripStopCatalog`).
class RoutePointModel {
  final String name;

  /// Id del lugar en el catálogo oficial (`travel-place`), si se pudo
  /// resolver; 0 en caso contrario.
  final int placeId;
  final double latitude;
  final double longitude;
  final RoutePointKind kind;

  /// Minutos transcurridos desde la salida del bus hasta este punto.
  /// 0 en el origen. Si [kind] es `stop`, es una estimación.
  final int offsetMinutes;

  /// `true` cuando el horario (o la parada) son estimados por la app.
  final bool estimated;

  const RoutePointModel({
    required this.name,
    this.placeId = 0,
    required this.latitude,
    required this.longitude,
    required this.kind,
    this.offsetMinutes = 0,
    this.estimated = false,
  });

  GeoPoint get geo => GeoPoint(latitude, longitude);

  /// Etiqueta del rol del punto para la UI.
  String get roleLabel {
    switch (kind) {
      case RoutePointKind.origin:
        return 'Terminal de salida';
      case RoutePointKind.stop:
        return 'Parada probable';
      case RoutePointKind.destination:
        return 'Destino';
    }
  }

  /// `08:30` (hora estimada = salida + [offsetMinutes]).
  String timeLabel(DateTime departure) {
    final t = departure.add(Duration(minutes: offsetMinutes));
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

/// Ruta completa del bus resuelta para el seguimiento en tiempo real:
/// origen → paradas probables → destino, con distancias viales
/// aproximadas y horarios estimados.
class TrackingRouteModel {
  /// Puntos ordenados de origen a destino.
  final List<RoutePointModel> points;

  /// Distancia vial acumulada en cada punto (km); `cumulativeKm[i]` es
  /// la distancia del origen al punto `i`. Alineado con [points].
  final List<double> cumulativeKm;

  /// Distancia vial total aproximada (km).
  final double totalKm;

  /// Duración total del viaje en minutos: la que reporta la API para
  /// el trayecto, o la estimada a partir de la distancia (ver
  /// [timesEstimated]).
  final int totalMinutes;

  /// Salida programada del bus.
  final DateTime departure;

  /// `true` si la duración y los horarios intermedios se estimaron a
  /// partir de la distancia vial (la API no incluyó duración en la
  /// reserva) — la UI lo señala como estimación.
  final bool timesEstimated;

  /// Polilínea para proyectar posiciones (nodos de la ruta).
  List<GeoPoint> get polyline => points.map((p) => p.geo).toList();

  /// Hora de llegada estimada al destino.
  DateTime get arrivalEstimated =>
      departure.add(Duration(minutes: totalMinutes));

  const TrackingRouteModel({
    required this.points,
    required this.cumulativeKm,
    required this.totalKm,
    required this.totalMinutes,
    required this.departure,
    required this.timesEstimated,
  });

  /// Punto de la ruta más cercano a [position]: `(punto, distancia km)`.
  ///
  /// Lanza [StateError] si [points] está vacío (no debería ocurrir:
  /// `TripStopCatalog.buildRoute` nunca devuelve una ruta vacía).
  (RoutePointModel, double) nearestPoint(GeoPoint position) {
    if (points.isEmpty) {
      throw StateError('nearestPoint llamado sobre una ruta vacía');
    }
    RoutePointModel best = points.first;
    var bestKm = double.infinity;
    for (final p in points) {
      final d = GeoUtils.haversineKm(position, p.geo);
      if (d < bestKm) {
        bestKm = d;
        best = p;
      }
    }
    return (best, bestKm);
  }

  /// Proyecta [position] sobre la ruta vial.
  ///
  /// Devuelve `(alongKm, crossKm)`: km recorridos sobre la carretera
  /// hasta la proyección del usuario y distancia perpendicular a la
  /// ruta (0 si va sobre ella).
  (double, double) projectOnRoad(GeoPoint position) {
    if (cumulativeKm.length < 2) {
      return (
        0,
        points.isEmpty ? 0 : GeoUtils.haversineKm(position, points.first.geo),
      );
    }
    final (seg, t, crossKm) = GeoUtils.projectOnPolyline(position, polyline);
    final start = cumulativeKm[seg];
    final end = cumulativeKm[seg + 1];
    return (start + t * (end - start), crossKm);
  }

  /// Coordenada interpolada a [km] kilómetros viales desde el origen
  /// (posición estimada del bus), coherente con [cumulativeKm].
  GeoPoint? pointAtKm(double km) {
    if (points.isEmpty) return null;
    if (points.length == 1 || km <= 0) return points.first.geo;

    for (var i = 0; i < points.length - 1; i++) {
      final a = cumulativeKm[i];
      final b = cumulativeKm[i + 1];
      if (km <= b || i == points.length - 2) {
        final t = b == a ? 0.0 : ((km - a) / (b - a)).clamp(0.0, 1.0);
        final p1 = points[i];
        final p2 = points[i + 1];
        return GeoPoint(
          p1.latitude + (p2.latitude - p1.latitude) * t,
          p1.longitude + (p2.longitude - p1.longitude) * t,
        );
      }
    }
    return points.last.geo;
  }

  /// Índice del tramo donde está el bus a [km] km del origen.
  int segmentIndexAtKm(double km) {
    for (var i = 0; i < points.length - 1; i++) {
      if (km <= cumulativeKm[i + 1]) return i;
    }
    return math.max(0, points.length - 2);
  }
}
