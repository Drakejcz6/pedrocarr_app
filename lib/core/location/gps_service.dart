import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/geo_point.dart';
import '../permissions/permission_service.dart';

// Re-export para no romper a los consumidores históricos que importan
// este archivo esperando obtener `GeoPoint` de rebote
// (offline_route_map.dart, tracking_screen.dart, etc.).
export '../../data/models/geo_point.dart' show GeoPoint;

/// Servicio de GPS del usuario, usado para el tracking del bus:
///  - obtiene la posición actual (con permiso en tiempo de ejecución),
///  - ofrece un stream de posición para tracking en vivo,
///  - abre Google Maps con la ruta desde el usuario hasta la terminal.
class GpsService {
  GpsService._();

  static final GpsService instance = GpsService._();

  /// Indica si el GPS del dispositivo está activado.
  Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  /// Devuelve la posición actual del usuario o `null` si el permiso fue
  /// denegado, el GPS está apagado o falla la lectura.
  ///
  /// Devuelve también el resultado del permiso para que la UI pueda
  /// mostrar el motivo cuando `position == null`.
  Future<(GeoPoint?, PermissionOutcome)> getCurrentLocation() async {
    final outcome = await PermissionService.instance.requestLocation();
    if (outcome != PermissionOutcome.granted) return (null, outcome);

    if (!await Geolocator.isLocationServiceEnabled()) {
      return (null, PermissionOutcome.serviceDisabled);
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      );
      return (GeoPoint(position.latitude, position.longitude), outcome);
    } catch (_) {
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) {
          return (GeoPoint(last.latitude, last.longitude), outcome);
        }
      } catch (_) {}
      return (null, outcome);
    }
  }

  /// Stream de posiciones continuo (tracking del bus en vivo).
  ///
  /// Filtro de 10 m para no saturar de lecturas cuando el usuario está
  /// quieto; cada posición llega con su precisión, velocidad y marca
  /// de tiempo para la pantalla de seguimiento en tiempo real.
  Stream<GeoPoint> positionStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 10,
      ),
    ).map((p) => GeoPoint(
          p.latitude,
          p.longitude,
          accuracy: p.accuracy,
          speedKmh: p.speed * 3.6,
          timestamp: p.timestamp,
        ));
  }

  /// Abre la configuración de ubicación del sistema (cuando el GPS
  /// está apagado o el permiso fue denegado permanentemente).
  Future<bool> openLocationSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } catch (_) {
      return false;
    }
  }

  /// Abre Google Maps en el navegador externo con la ruta
  /// "posición del usuario → destino (terminal)".
  Future<bool> openMapsDirections({
    required GeoPoint origin,
    required String destination,
  }) async {
    final dest = Uri.encodeComponent(destination);
    final url =
        'https://www.google.com/maps/dir/?api=1&origin=${origin.latitude},${origin.longitude}'
        '&destination=$dest&travelmode=driving';
    return _launch(url);
  }

  Future<bool> _launch(String url) async {
    try {
      final uri = Uri.parse(url);
      if (!await canLaunchUrl(uri)) return false;
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
