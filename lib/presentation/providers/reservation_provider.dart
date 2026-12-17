import 'package:flutter/foundation.dart';

import '../../core/network/api_exception.dart';
import '../../core/notifications/local_notifications_service.dart';
import '../../core/offline/connectivity_service.dart';
import '../../core/storage/session_manager.dart';
import '../../data/models/passenger_model.dart';
import '../../data/models/reservation_model.dart';
import '../../data/models/trip_model.dart';
import '../../data/repositories/reservation_repository.dart';

/// Reservas: estado del wizard de 5 pasos, mis reservas (con caché
/// offline + sincronización) y políticas de notificaciones locales
/// (confirmación del pasaje y recordatorio 1 día antes del viaje).
class ReservationProvider extends ChangeNotifier {
  ReservationProvider();

  final ReservationRepository _repository = ReservationRepository.instance;
  final LocalNotificationsService _notifications = LocalNotificationsService.instance;

  // ════════════════ WIZARD DE RESERVA ════════════════════════════════
  static const int totalSteps = 5;

  TripModel? _wizardTrip;
  TripModel? get wizardTrip => _wizardTrip;

  int _currentStep = 0;
  int get currentStep => _currentStep;

  List<PassengerModel> _passengers = [];
  List<PassengerModel> get passengers => _passengers;

  String _contactPhone = '';
  String get contactPhone => _contactPhone;

  String _contactEmail = '';
  String get contactEmail => _contactEmail;

  bool _acceptTerms = false;
  bool get acceptTerms => _acceptTerms;

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  String _submitError = '';
  String get submitError => _submitError;

  ReservationModel? _lastCreatedReservation;
  ReservationModel? get lastCreatedReservation => _lastCreatedReservation;

  void startWizard(TripModel trip, {int initialPassengers = 1}) {
    _wizardTrip = trip;
    _currentStep = 0;
    _passengerCount = initialPassengers.clamp(1, 6);
    _passengers = List.generate(_passengerCount, (_) => PassengerModel.empty());
    _contactPhone = '';
    _contactEmail = '';
    _acceptTerms = false;
    _submitError = '';
    _lastCreatedReservation = null;
    notifyListeners();
  }

  int _passengerCount = 1;
  int get passengerCount => _passengerCount;

  void setPassengerCount(int count) {
    _passengerCount = count.clamp(1, 6);
    while (_passengers.length < _passengerCount) {
      _passengers = [..._passengers, PassengerModel.empty()];
    }
    if (_passengers.length > _passengerCount) {
      _passengers = _passengers.sublist(0, _passengerCount);
    }
    notifyListeners();
  }

  void updatePassenger(
    int index, {
    String? firstName,
    String? lastName,
    String? documentNumber,
    Genre? genre,
    DateTime? birthDay,
  }) {
    if (index < 0 || index >= _passengers.length) return;
    _passengers[index] = _passengers[index].copyWith(
      firstName: firstName,
      lastName: lastName,
      documentNumber: documentNumber,
      genre: genre,
      birthDay: birthDay,
    );
    notifyListeners();
  }

  void setContactPhone(String phone) {
    _contactPhone = phone;
    notifyListeners();
  }

  void setContactEmail(String email) {
    _contactEmail = email;
    notifyListeners();
  }

  void toggleTerms() {
    _acceptTerms = !_acceptTerms;
    _submitError = '';
    notifyListeners();
  }

  void advanceStep() {
    if (_currentStep < totalSteps - 1) {
      _currentStep++;
      notifyListeners();
    }
  }

  void goBackStep() {
    if (_currentStep > 0) {
      _currentStep--;
      notifyListeners();
    }
  }

  void resetWizard() {
    _wizardTrip = null;
    _currentStep = 0;
    _passengers = [];
    _passengerCount = 1;
    _contactPhone = '';
    _contactEmail = '';
    _acceptTerms = false;
    _submitError = '';
    notifyListeners();
  }

  /// Envía `POST /reservation-group` con el estado del wizard
  /// (payload oficial: Members + Reservations + Datatrip + Contact).
  Future<ReservationModel?> submitReservation() async {
    final trip = _wizardTrip;
    if (trip == null) return null;

    if (!_acceptTerms) {
      _submitError = 'Debes aceptar los términos y condiciones.';
      notifyListeners();
      return null;
    }

    if (_passengers.any((p) => p.birthDay == null)) {
      _submitError =
          'Indica la fecha de nacimiento de cada pasajero (la exige el '
          'backend para clasificar el pasaje).';
      notifyListeners();
      return null;
    }

    _isSubmitting = true;
    _submitError = '';
    notifyListeners();
    try {
      final created = await _repository.createReservation(
        trip: trip,
        passengers: _passengers,
        contactPhone: _contactPhone,
        contactEmail: _contactEmail,
        currency: SessionManager.instance.currency,
        language: SessionManager.instance.language,
      );
      _lastCreatedReservation = created;
      await refreshReservations(silent: true);
      return created;
    } on ApiException catch (e) {
      _submitError = e.friendlyMessage;
    } on ConnectionException catch (e) {
      _submitError = e.message;
    } catch (e) {
      _submitError = friendlyError(e);
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
    return null;
  }

  // ════════════════ MIS RESERVAS ════════════════════════════════════
  List<ReservationModel> _reservations = [];
  List<ReservationModel> get reservations => _reservations;

  List<ReservationModel> get upcomingReservations => _reservations
      .where((r) => r.isUpcoming && r.status != ReservationStatus.cancelled)
      .toList();

  List<ReservationModel> get pastReservations => _reservations
      .where((r) => !r.isUpcoming || r.status == ReservationStatus.cancelled)
      .toList();

  int get upcomingCount => upcomingReservations.length;

  ReservationModel? _selectedReservation;
  ReservationModel? get selectedReservation => _selectedReservation;

  bool _isLoadingReservations = false;
  bool get isLoadingReservations => _isLoadingReservations;

  bool _isOfflineData = false;
  bool get isOfflineData => _isOfflineData;

  String _reservationsError = '';
  String get reservationsError => _reservationsError;

  DateTime? _lastUpdate;
  DateTime? get lastUpdate => _lastUpdate;

  bool _authRequired = false;
  bool get authRequired => _authRequired;

  /// Refresca las reservas con el servidor y detecta cambios de estado.
  /// Sin conexión sirve la caché local automáticamente (repositorio).
  Future<void> refreshReservations({bool silent = false}) async {
    if (!SessionManager.instance.isLoggedIn) {
      _authRequired = true;
      _reservations = [];
      notifyListeners();
      return;
    }
    _authRequired = false;
    if (!silent) {
      _isLoadingReservations = true;
      _reservationsError = '';
      notifyListeners();
    }
    try {
      final fresh = await _repository.getReservations();
      final previousById = <String, ReservationModel>{
        for (final r in _reservations) r.id: r,
      };
      _reservations = fresh;
      _reservationsError = '';
      _lastUpdate = DateTime.now();
      _isOfflineData = false;
      await _applyNotificationPolicies(previousById, fresh);
    } on ConnectionException catch (e) {
      _isOfflineData = true;
      if (_reservations.isEmpty && !silent) {
        _reservationsError = e.message;
      }
    } on ApiException catch (e) {
      if (!silent) _reservationsError = e.friendlyMessage;
    } catch (e) {
      if (!silent) _reservationsError = friendlyError(e);
    } finally {
      _isLoadingReservations = false;
      notifyListeners();
    }
  }

  /// Abre el detalle de una reserva (online, o caché si no hay red).
  Future<void> openReservation(String id) async {
    _isLoadingReservations = true;
    _selectedReservation = null;
    notifyListeners();
    try {
      _selectedReservation = await _repository.getReservation(id);
    } on ConnectionException {
      _isOfflineData = true;
    } on ApiException catch (e) {
      _reservationsError = e.friendlyMessage;
    } catch (e) {
      _reservationsError = friendlyError(e);
    } finally {
      _isLoadingReservations = false;
      notifyListeners();
    }
  }

  Future<bool> cancelReservation(String id) async {
    try {
      await _repository.cancelReservation(id);
      await _notifications.cancelReservationNotifications(id);
      await refreshReservations(silent: true);
      return true;
    } on ConnectionException catch (e) {
      _reservationsError = e.message;
    } on ApiException catch (e) {
      _reservationsError = e.friendlyMessage;
    } catch (e) {
      _reservationsError = friendlyError(e);
    }
    notifyListeners();
    return false;
  }

  /// Detecta cambios de estado tras sincronizar:
  ///  - pendiente → confirmada: notifica la confirmación del pasaje.
  ///  - confirmada y futura: (re)programa el recordatorio de 1 día antes.
  ///  - cancelada/rechazada: cancela sus notificaciones.
  Future<void> _applyNotificationPolicies(
    Map<String, ReservationModel> previousById,
    List<ReservationModel> fresh,
  ) async {
    for (final r in fresh) {
      final old = previousById[r.id];
      final confirmed = r.status == ReservationStatus.confirmed;
      final departure = r.departureDateTime ?? r.departure;
      final route = r.routeLabel;
      final code = r.code.isEmpty ? r.id : r.code;

      if (confirmed && departure != null && r.isUpcoming) {
        if (old != null && old.status == ReservationStatus.pending) {
          await _notifications.notifyTicketConfirmed(
            reservationId: r.id,
            code: code,
            route: route,
            departure: departure,
          );
        } else {
          await _notifications.scheduleTravelReminder(
            reservationId: r.id,
            code: code,
            route: route,
            departure: departure,
          );
        }
      }

      if (r.status == ReservationStatus.cancelled ||
          r.status == ReservationStatus.rejected) {
        await _notifications.cancelReservationNotifications(r.id);
      }
    }
  }

  /// Indica si hay conexión (para banners de modo offline).
  bool get isOnline => ConnectivityService.instance.isOnline;
}
