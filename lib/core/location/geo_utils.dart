import 'dart:math' as math;

import '../../data/models/geo_point.dart';

/// Utilidades geodésicas para el seguimiento en tiempo real.
///
/// Todas las distancias están en kilómetros. Se usa Haversine para
/// distancias exactas y una proyección equirectangular local para
/// proyectar puntos sobre polilíneas (a la escala de Cuba el error es
/// menor al 0,5 %, suficiente para el tracking).
class GeoUtils {
  GeoUtils._();

  /// Radio medio de la Tierra en km.
  static const double _earthRadiusKm = 6371.01;

  /// Distancia Haversine (km) entre dos puntos.
  static double haversineKm(GeoPoint a, GeoPoint b) {
    final p1 = _rad(a.latitude);
    final p2 = _rad(b.latitude);
    final dp = p2 - p1;
    final dl = _rad(b.longitude - a.longitude);
    final h = math.pow(math.sin(dp / 2), 2) +
        math.cos(p1) * math.cos(p2) * math.pow(math.sin(dl / 2), 2);
    return 2 * _earthRadiusKm * math.asin(math.min(1, math.sqrt(h)));
  }

  /// Proyecta [p] sobre la polilínea [polyline] (geometría
  /// equirectangular local).
  ///
  /// Devuelve `(segmentIndex, t, crossKm)`:
  ///  - `segmentIndex`: tramo `polyline[i] → polyline[i+1]` más cercano.
  ///  - `t`: fracción (0–1) dentro de ese tramo.
  ///  - `crossKm`: distancia perpendicular de [p] a la polilínea, en km.
  ///
  /// El llamador convierte `segmentIndex`+`t` a kilómetros según su
  /// modelo (haversine o pesos viales).
  static (int, double, double) projectOnPolyline(
    GeoPoint p,
    List<GeoPoint> polyline,
  ) {
    if (polyline.isEmpty) return (0, 0, 0);
    if (polyline.length == 1) {
      return (0, 0, haversineKm(p, polyline.first));
    }

    // Centro local de la proyección (media de los nodos).
    final lat0 =
        polyline.fold<double>(0, (s, q) => s + q.latitude) / polyline.length;
    final cosLat0 = math.cos(_rad(lat0));

    // Proyección equirectangular local en km reales:
    //   x = rad(lng) · R_km · cos(lat0)   (este)
    //   y = rad(lat) · R_km               (norte)
    // NOTA: antes se multiplicaba por 111.32/110.57 (km por GRADO)
    // sobre radianes, lo que devolvía crossKm escalado por π/180.
    double px(GeoPoint q) => _rad(q.longitude) * _earthRadiusKm * cosLat0;
    double py(GeoPoint q) => _rad(q.latitude) * _earthRadiusKm;

    final ux = px(p), uy = py(p);

    var bestSeg = 0;
    var bestT = 0.0;
    var bestCross = double.infinity;

    for (var i = 0; i < polyline.length - 1; i++) {
      final a = polyline[i];
      final b = polyline[i + 1];
      final ax = px(a), ay = py(a);
      final bx = px(b), by = py(b);

      final abx = bx - ax, aby = by - ay;
      final abLen2 = abx * abx + aby * aby;
      var t = abLen2 == 0 ? 0.0 : ((ux - ax) * abx + (uy - ay) * aby) / abLen2;
      t = t.clamp(0.0, 1.0).toDouble();

      final cx = ax + t * abx, cy = ay + t * aby;
      final crossKm = math.sqrt((ux - cx) * (ux - cx) + (uy - cy) * (uy - cy));

      if (crossKm < bestCross) {
        bestCross = crossKm;
        bestT = t;
        bestSeg = i;
      }
    }

    return (bestSeg, bestT, bestCross);
  }

  /// Punto interpolado a [alongKm] km desde el inicio de la polilínea.
  /// Devuelve `null` si la polilínea está vacía.
  static GeoPoint? pointAlongPolyline(List<GeoPoint> polyline, double alongKm) {
    if (polyline.isEmpty) return null;
    if (polyline.length == 1) return polyline.first;

    var remaining = alongKm;
    for (var i = 0; i < polyline.length - 1; i++) {
      final a = polyline[i];
      final b = polyline[i + 1];
      final segKm = haversineKm(a, b);
      if (remaining <= segKm) {
        final t =
            segKm == 0 ? 0.0 : (remaining / segKm).clamp(0.0, 1.0).toDouble();
        return GeoPoint(
          a.latitude + (b.latitude - a.latitude) * t,
          a.longitude + (b.longitude - a.longitude) * t,
        );
      }
      remaining -= segKm;
    }
    return polyline.last;
  }

  /// Formatea una distancia: `850 m`, `3,2 km`, `1 240 km`.
  static String formatKm(double km) {
    if (km < 1) return '${(km * 1000).round()} m';
    if (km < 10) {
      final s = km.toStringAsFixed(1).replaceAll('.', ',');
      return '$s km';
    }
    final rounded = km.round();
    // Inserta un espacio tras cada dígito que tenga un múltiplo de 3 a
    // su derecha: 1240 → "1 240", 1234567 → "1 234 567".
    final s = rounded
        .toString()
        .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]} ');
    return '$s km';
  }

  /// Formatea una duración en minutos: `2 h 15 min`, `48 min`,
  /// `menos de 1 min`, `—`.
  static String formatMinutes(int minutes) {
    if (minutes < 0) return '—';
    if (minutes == 0) return 'menos de 1 min';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h <= 0) return '$m min';
    return m == 0 ? '$h h' : '$h h $m min';
  }

  static double _rad(double deg) => deg * math.pi / 180;
}
