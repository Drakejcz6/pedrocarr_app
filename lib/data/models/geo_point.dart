/// Coordenada geográfica simple.
///
/// [accuracy], [speedKmh] y [timestamp] son opcionales: se rellenan con
/// la lectura en vivo del GPS (stream) y quedan vacíos en lecturas de
/// una sola posición de bajo costo.
class GeoPoint {
  final double latitude;
  final double longitude;

  /// Precisión de la lectura en metros (radio 68 %).
  final double? accuracy;

  /// Velocidad del dispositivo en km/h (si el GPS la reporta).
  final double? speedKmh;

  /// Momento de la lectura.
  final DateTime? timestamp;

  const GeoPoint(
    this.latitude,
    this.longitude, {
    this.accuracy,
    this.speedKmh,
    this.timestamp,
  });

  @override
  String toString() => '$latitude, $longitude';
}
