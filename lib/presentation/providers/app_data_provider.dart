import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_exception.dart';
import '../../core/notifications/local_notifications_service.dart';
import '../../core/offline/connectivity_service.dart';
import '../../core/offline/sync_service.dart';
import '../../data/models/app_notification_model.dart';
import '../../data/models/banner_model.dart';
import '../../data/models/destination_model.dart';
import '../../data/repositories/home_repository.dart';
import 'reservation_provider.dart';

/// Datos globales de la app: contenido del inicio (con caché offline),
/// estado de conectividad, sincronización con el servidor e historial
/// de notificaciones locales.
class AppDataProvider extends ChangeNotifier {
  AppDataProvider();

  final HomeRepository _homeRepository = HomeRepository.instance;
  final LocalNotificationsService _localNotifications = LocalNotificationsService.instance;

  bool _bootstrapped = false;

  // ── Conectividad / sincronización ─────────────────────────────────
  bool _isOnline = true;
  bool get isOnline => _isOnline;

  bool _isSyncing = false;
  bool get isSyncing => _isSyncing;

  DateTime? _lastSyncAt;
  DateTime? get lastSyncAt =>
      _lastSyncAt ?? SyncService.instance.lastSyncAt;

  // ── Contenido del inicio ───────────────────────────────────────────
  List<BannerModel> _banners = [];
  List<BannerModel> get banners => _banners;

  List<DestinationModel> _popularDestinations = [];
  List<DestinationModel> get popularDestinations => _popularDestinations;

  bool _isLoadingHome = false;
  bool get isLoadingHome => _isLoadingHome;

  String _homeError = '';
  String get homeError => _homeError;

  // ── Historial de notificaciones ─────────────────────────────────────
  List<AppNotificationModel> _notifications = [];
  List<AppNotificationModel> get notifications => _notifications;

  ReservationProvider? _reservationProvider;
  StreamSubscription<bool>? _connectivitySub;
  Timer? _periodicTimer;

  /// Se llama desde el SplashScreen con los providers ya creados.
  /// Registra las tareas de sincronización y arranca la escucha de red.
  Future<void> bootstrap({required ReservationProvider reservationProvider}) async {
    if (_bootstrapped) return;
    _bootstrapped = true;
    _reservationProvider = reservationProvider;

    // Estado de conexión inicial.
    _isOnline = ConnectivityService.instance.isOnline;
    _connectivitySub = ConnectivityService.instance.onStatusChanged.listen((online) {
      _isOnline = online;
      notifyListeners();
      if (online) {
        // Vuelta la conexión → sincronizar todo con el servidor.
        unawaited(syncNow());
      }
    });

    // Sincronización periódica (actualiza los datos si cambiaron).
    _periodicTimer = Timer.periodic(
      const Duration(minutes: AppConstants.syncIntervalMinutes),
      (_) {
        if (ConnectivityService.instance.isOnline) {
          unawaited(syncNow());
        }
      },
    );

    // Tareas de sincronización registradas.
    SyncService.instance.registerTask('home', () async {
      await refreshHome();
    });
    SyncService.instance.registerTask('reservations', () async {
      await _reservationProvider?.refreshReservations(silent: true);
    });

    unawaited(refreshHome());
    unawaited(loadNotifications());
  }

  /// Ejecuta una sincronización completa con el servidor.
  Future<void> syncNow() async {
    if (_isSyncing) return;
    _isSyncing = true;
    notifyListeners();
    try {
      await SyncService.instance.syncAll();
      await loadNotifications();
    } finally {
      _isSyncing = false;
      _lastSyncAt = DateTime.now();
      notifyListeners();
    }
  }

  // ── Inicio ─────────────────────────────────────────────────────────
  Future<void> refreshHome() async {
    _isLoadingHome = true;
    _homeError = '';
    notifyListeners();
    try {
      final banners = await _homeRepository.getBanners();
      _banners = banners;
    } on ConnectionException {
      // Sin red: se conserva lo cacheado (repositorio) o queda vacío.
    } catch (e) {
      _homeError = friendlyErrorMessage(e);
    }
    try {
      final destinations = await _homeRepository.getPopularDestinations();
      _popularDestinations = destinations;
    } catch (_) {}
    _isLoadingHome = false;
    notifyListeners();
  }

  String friendlyErrorMessage(Object e) {
    if (e is ConnectionException) return e.message;
    return 'No se pudo cargar el contenido.';
  }

  // ── Notificaciones ─────────────────────────────────────────────────
  Future<void> loadNotifications() async {
    _notifications = await _localNotifications.getHistory();
    notifyListeners();
  }

  Future<void> clearNotifications() async {
    await _localNotifications.clearHistory();
    _notifications = [];
    notifyListeners();
  }

  /// Envía una notificación local de prueba (pantalla Perfil).
  Future<void> sendTestNotification() async {
    await _localNotifications.requestPermissions();
    await _localNotifications.notifyGeneral(
      title: 'Notificaciones activas',
      body: 'Recibirás la confirmación de tus pasajes y el recordatorio '
          '1 día antes de cada viaje.',
    );
    await loadNotifications();
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    _periodicTimer?.cancel();
    super.dispose();
  }
}
