import '../models/geo_point.dart';
import '../models/reservation_model.dart';
import '../models/route_point_model.dart';

/// Un lugar del catálogo oficial de PEDROCARR con su coordenada
/// aproximada (datos geográficos públicos de cada ciudad).
class CatalogPlace {
  final int id;
  final String name;
  final double latitude;
  final double longitude;

  /// Nombre normalizado (mayúsculas, sin acentos) para búsqueda.
  final String normalized;

  CatalogPlace(this.id, this.name, this.latitude, this.longitude)
      : normalized = TripStopCatalog.normalize(name);

  GeoPoint get geo => GeoPoint(latitude, longitude);
}

/// Catálogo vial de Cuba para el seguimiento en tiempo real del bus.
///
/// ── De dónde sale cada dato ──────────────────────────────────────────
///  - **Lugares e ids**: catálogo real `GET /travel-place` de
///    api.pedrocarr.com (20 lugares, verificado en vivo). Los ids son
///    los mismos que alimentan `OriginId`/`DestinationId` de
///    `search-front`.
///  - **Coordenadas**: centros urbanos aproximados de cada ciudad
///    (datos geográficos públicos; la terminal real puede desplazarse
///    1–3 km respecto al centro).
///  - **Grafo vial**: carreteras reales de Cuba (Carretera Central,
///    autopistas y ramales) con distancias aproximadas.
///  - **Duración**: si la reserva no trae duración, se estima con
///    [_defaultAvgSpeedKmH], calibrada con las duraciones oficiales
///    que devuelve `search-front` (La Habana→Santiago 935 min ≈ 905 km
///    viales → 58 km/h; →Camagüey 560 min ≈ 582 km → 62 km/h).
///
/// La API no publica el manifiesto de paradas por viaje ni el GPS del
/// bus: las paradas intermedias son **probables** (ciudades del
/// catálogo que quedan de paso en el camino vial más corto) y la
/// posición del bus es una **estimación sobre el itinerario**. La UI
/// siempre lo señala. El GPS del usuario sí es en tiempo real.
class TripStopCatalog {
  TripStopCatalog._();

  /// Velocidad media calibrada con las duraciones oficiales de la API
  /// (km/h), para estimar horarios cuando la reserva no trae duración.
  static const double _defaultAvgSpeedKmH = 58;

  /// Redondeo de los minutos estimados a múltiplos de 5.
  static const int _minuteStep = 5;

  /// Lugares del catálogo oficial (`travel-place`, verificado en vivo)
  /// con coordenadas urbanas aproximadas.
  static final List<CatalogPlace> places = [
    CatalogPlace(1, 'AERO HABANA TERMINAL3', 23.0206, -82.4142),
    CatalogPlace(2, 'LA HABANA', 23.1136, -82.3666),
    CatalogPlace(5, 'CIEGO DE AVILA', 21.7789, -78.7669),
    CatalogPlace(6, 'CAMAGUEY', 21.3808, -77.9169),
    CatalogPlace(7, 'LAS TUNAS', 20.9614, -76.9511),
    CatalogPlace(8, 'HOLGUIN', 20.8872, -76.2631),
    CatalogPlace(10, 'BAYAMO', 20.3789, -76.6442),
    CatalogPlace(11, 'SANTIAGO DE CUBA', 20.0247, -75.8219),
    CatalogPlace(12, 'GUANTANAMO', 20.1434, -75.2133),
    CatalogPlace(15, 'VARADERO', 23.1911, -81.2039),
    CatalogPlace(16, 'AERO VARADERO', 23.0397, -81.4717),
    CatalogPlace(53, 'MATANZAS', 23.0411, -81.5775),
    CatalogPlace(60, 'SANTA CLARA', 22.4069, -79.9644),
    CatalogPlace(61, 'SANCTI SPIRITUS', 21.9431, -79.4444),
    CatalogPlace(68, 'BARACOA', 20.3417, -74.4936),
    CatalogPlace(72, 'PINAR DEL RIO', 22.4167, -83.7006),
    CatalogPlace(76, 'MANZANILLO', 20.3442, -77.1150),
    CatalogPlace(77, 'CIENFUEGOS', 22.1450, -80.4356),
    CatalogPlace(78, 'TRINIDAD', 21.8043, -79.9750),
    CatalogPlace(79, 'PUERTO PADRE', 21.0833, -76.6167),
  ];

  /// Aristas del grafo vial (ambas direcciones) con distancia vial
  /// aproximada en km: Carretera Central, autopistas y ramales.
  static final Map<int, Map<int, double>> _roads = _buildRoads();

  static Map<int, Map<int, double>> _buildRoads() {
    // (idA, idB, km viales aproximados)
    const edges = <(int, int, double)>[
      (2, 1, 18), // La Habana – Aeropuerto José Martí T3
      (2, 72, 157), // La Habana – Pinar del Río (autopista)
      (2, 53, 100), // La Habana – Matanzas (autopista)
      (53, 16, 25), // Matanzas – Aeropuerto Varadero
      (16, 15, 20), // Aeropuerto Varadero – Varadero (Vía Blanca)
      (53, 60, 172), // Matanzas – Santa Clara (Carretera Central)
      (60, 77, 67), // Santa Clara – Cienfuegos
      (77, 78, 85), // Cienfuegos – Trinidad
      (60, 78, 85), // Santa Clara – Trinidad (por Falcón)
      (60, 61, 85), // Santa Clara – Sancti Spíritus
      (61, 5, 90), // Sancti Spíritus – Ciego de Ávila
      (5, 6, 135), // Ciego de Ávila – Camagüey
      (6, 7, 135), // Camagüey – Las Tunas
      (7, 79, 45), // Las Tunas – Puerto Padre (ramal)
      (7, 8, 105), // Las Tunas – Holguín
      (7, 10, 70), // Las Tunas – Bayamo
      (10, 76, 70), // Bayamo – Manzanillo (ramal)
      (8, 11, 140), // Holguín – Santiago de Cuba
      (10, 11, 120), // Bayamo – Santiago de Cuba (Contramaestre)
      (8, 10, 95), // Holguín – Bayamo (Cacocum)
      (11, 12, 85), // Santiago – Guantánamo
      (12, 68, 120), // Guantánamo – Baracoa (La Farola)
    ];
    final map = <int, Map<int, double>>{};
    for (final (a, b, km) in edges) {
      map.putIfAbsent(a, () => {})[b] = km;
      map.putIfAbsent(b, () => {})[a] = km;
    }
    return map;
  }

  /// Normaliza un nombre para búsqueda: mayúsculas, sin acentos,
  /// sin espacios redundantes.
  static String normalize(String raw) {
    var s = raw.trim().toUpperCase();
    const accents = 'ÁÉÍÓÚÜÑ';
    const plain = 'AEIOUUN';
    for (var i = 0; i < accents.length; i++) {
      s = s.replaceAll(accents[i], plain[i]);
    }
    s = s.replaceAll(RegExp(r'\s+'), ' ');
    return s;
  }

  /// Resuelve un lugar del catálogo por id o nombre.
  ///
  /// Estrategia: primero por id; luego coincidencia exacta del nombre
  /// normalizado; por último contención (una dirección de terminal
  /// contiene el nombre de la ciudad). En la contención gana el
  /// catálogo con el nombre más largo.
  static CatalogPlace? resolve({int? id, String? name}) {
    if (id != null && id > 0) {
      final byId = places.where((p) => p.id == id).firstOrNull;
      if (byId != null) return byId;
    }
    final n = normalize(name ?? '');
    if (n.isEmpty) return null;

    for (final p in places) {
      if (p.normalized == n) return p;
    }
    CatalogPlace? best;
    for (final p in places) {
      if (n.contains(p.normalized)) {
        if (best == null || p.normalized.length > best.normalized.length) {
          best = p;
        }
      }
    }
    return best;
  }

  /// Camino más corto (Dijkstra) entre dos lugares del catálogo.
  /// Devuelve la secuencia de lugares, o `null` si no hay conexión.
  static List<CatalogPlace>? _shortestPath(CatalogPlace a, CatalogPlace b) {
    if (a.id == b.id) return [a];

    final dist = <int, double>{a.id: 0};
    final prev = <int, int>{};
    final visited = <int>{};
    final pending = <int>{a.id};

    while (pending.isNotEmpty) {
      var current = -1;
      var best = double.infinity;
      for (final id in pending) {
        final d = dist[id] ?? double.infinity;
        if (d < best) {
          best = d;
          current = id;
        }
      }
      if (current == -1) break;
      pending.remove(current);
      visited.add(current);

      if (current == b.id) break;

      final neighbors = _roads[current] ?? const <int, double>{};
      for (final e in neighbors.entries) {
        if (visited.contains(e.key)) continue;
        final nd = best + e.value;
        if (nd < (dist[e.key] ?? double.infinity)) {
          dist[e.key] = nd;
          prev[e.key] = current;
          pending.add(e.key);
        }
      }
    }

    if (!dist.containsKey(b.id)) return null;

    final path = <CatalogPlace>[];
    var cursor = b.id;
    while (true) {
      path.insert(0, places.firstWhere((p) => p.id == cursor));
      if (cursor == a.id) break;
      cursor = prev[cursor]!;
    }
    return path;
  }

  /// Construye la ruta de seguimiento para una reserva: origen →
  /// paradas probables (ciudades de paso en el camino vial más corto,
  /// excluyendo aeropuertos, que solo cuentan como extremos) →
  /// destino, con horarios estimados.
  ///
  /// Devuelve `null` si no se pueden resolver ambos extremos contra el
  /// catálogo (p. ej. un destino nuevo aún sin geolocalizar).
  static TrackingRouteModel? buildRoute({
    required ReservationModel reservation,
  }) {
    final origin =
        resolve(id: reservation.originId, name: reservation.originName) ??
            resolve(name: reservation.terminal);
    final destination = resolve(
        id: reservation.destinationId, name: reservation.destinationName);

    if (origin == null || destination == null) return null;

    final departure = reservation.departureDateTime ?? reservation.departure;
    if (departure == null) return null;

    final path = _shortestPath(origin, destination);
    if (path == null || path.isEmpty) return null;

    // Km acumulados por nodo del camino.
    final cum = <double>[0];
    for (var i = 0; i < path.length - 1; i++) {
      final km = _roads[path[i].id]![path[i + 1].id]!;
      cum.add(cum.last + km);
    }
    final totalKm = cum.last;
    if (totalKm <= 0) return null;

    // Duración total: la oficial si la reserva la trae; si no,
    // estimada con la velocidad media calibrada.
    final apiMinutes = reservation.durationMinutes;
    final int totalMinutes;
    final bool timesEstimated;
    if (apiMinutes > 0) {
      totalMinutes = apiMinutes;
      timesEstimated = false;
    } else {
      // km / (km/h) = horas → minutos, redondeado a múltiplos de 5.
      final rawMinutes = (totalKm / _defaultAvgSpeedKmH) * 60;
      totalMinutes = (rawMinutes / _minuteStep).ceil() * _minuteStep;
      timesEstimated = true;
    }

    // Puntos visibles: todos los nodos del camino menos los
    // aeropuertos intermedios.
    final points = <RoutePointModel>[];
    final visibleCum = <double>[];
    for (var i = 0; i < path.length; i++) {
      final p = path[i];
      final isOrigin = i == 0;
      final isDestination = i == path.length - 1;
      final isAirport = p.normalized.startsWith('AERO');
      if (!isOrigin && !isDestination && isAirport) continue;

      final offset = ((totalMinutes * cum[i]) / totalKm).round();
      final isStop = !isOrigin && !isDestination;
      points.add(RoutePointModel(
        name: _prettyName(p.name),
        placeId: p.id,
        latitude: p.latitude,
        longitude: p.longitude,
        kind: isOrigin
            ? RoutePointKind.origin
            : (isDestination
                ? RoutePointKind.destination
                : RoutePointKind.stop),
        offsetMinutes: isOrigin ? 0 : offset,
        // La hora del origen es la oficial de la reserva; los horarios
        // intermedios y de llegada son estimados (o se apoyan en la
        // duración oficial si la API la trae).
        estimated: isStop || (isDestination && timesEstimated),
      ));
      visibleCum.add(cum[i]);
    }

    return TrackingRouteModel(
      points: points,
      cumulativeKm: visibleCum,
      totalKm: totalKm,
      totalMinutes: totalMinutes,
      departure: departure,
      timesEstimated: timesEstimated,
    );
  }

  /// `CIEGO DE AVILA` → `Ciego de Ávila` (título con tildes) para la UI.
  static String _prettyName(String raw) {
    var title = raw.toLowerCase().split(' ').map((w) {
      if (w.isEmpty) return w;
      if (w == 'de' || w == 'del' || w == 'la' || w == 'el') return w;
      return w[0].toUpperCase() + w.substring(1);
    }).join(' ');
    title = title
        .replaceAll('avila', 'ávila')
        .replaceAll('espiritus', 'espíritus')
        .replaceAll('holguin', 'holguín')
        .replaceAll('rio', 'río')
        .replaceAll('guantanamo', 'guantánamo')
        .replaceAll('camaguey', 'camagüey')
        .replaceAll('aero habana', 'Aero Habana')
        .replaceAll('aero varadero', 'Aero Varadero');
    return title;
  }
}
