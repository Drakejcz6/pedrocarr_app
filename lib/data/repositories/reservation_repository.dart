import '../../core/constants/app_constants.dart';
import '../../core/network/api_exception.dart';
import '../../core/offline/offline_cache.dart';
import '../models/passenger_model.dart';
import '../models/reservation_model.dart';
import '../models/trip_model.dart';
import '../services/reservation_service.dart';

/// Repositorio de reservas con caché offline.
///
/// En línea: pide al servidor y guarda en la caché local.
/// Sin conexión: sirve las reservas guardadas (la capa de sincronización
/// refresca los datos cuando vuelve la red).
class ReservationRepository {
  ReservationRepository._();

  static final ReservationRepository instance = ReservationRepository._();

  final ReservationService _service = ReservationService.instance;
  final OfflineCache _cache = OfflineCache.instance;

  Future<ReservationModel> createReservation({
    required TripModel trip,
    required List<PassengerModel> passengers,
    required String contactPhone,
    required String contactEmail,
    required String currency,
    required String language,
  }) {
    // Requiere conexión: no se reserva en offline para evitar duplicados.
    return _service.createReservation(
      trip: trip,
      passengers: passengers,
      contactPhone: contactPhone,
      contactEmail: contactEmail,
      currency: currency,
      language: language,
    );
  }

  Future<List<ReservationModel>> getReservations({
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      final reservations =
          await _service.getReservations(limit: limit, offset: offset);
      // saveList serializa automáticamente objetos con toJson().
      await _cache.saveList(CacheKeys.reservations, reservations);
      return reservations;
    } on ConnectionException {
      final cached = await _cache.readList(CacheKeys.reservations);
      if (cached != null) {
        return cached.map(ReservationModel.fromJson).toList(growable: false);
      }
      rethrow;
    }
  }

  Future<ReservationModel> getReservation(String id) async {
    try {
      return await _service.getReservation(id);
    } on ConnectionException {
      // Detalle desde la caché de la lista.
      final cached = await _cache.readList(CacheKeys.reservations);
      if (cached != null) {
        for (final item in cached) {
          final reservation = ReservationModel.fromJson(item);
          if (reservation.id == id) return reservation;
        }
      }
      rethrow;
    }
  }

  Future<void> cancelReservation(String id) => _service.cancelReservation(id);
}
