import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../config/app_navigator.dart';
import '../constants/app_constants.dart';
import '../permissions/permission_service.dart';
import '../../data/models/app_notification_model.dart';

/// Notificaciones push locales de PEDROCARR:
///
///  - **Generales**: avisos normales de la app.
///  - **Confirmación de pasaje**: al confirmarse el pago de una reserva.
///  - **Recordatorio de viaje**: programada 1 día antes de la fecha
///    de salida del viaje.
///
/// También guarda un historial local consultable desde la app.
class LocalNotificationsService {
  LocalNotificationsService._();

  static final LocalNotificationsService instance = LocalNotificationsService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  static const String _generalChannelId = 'pedrocarr_general';
  static const String _travelChannelId = 'pedrocarr_travel';
  static const int _maxHistory = 50;

  bool _initialized = false;

  // ── Inicialización ────────────────────────────────────────────────
  Future<void> init() async {
    if (_initialized) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(android: android, iOS: darwin, macOS: darwin);

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    final androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(const AndroidNotificationChannel(
      _generalChannelId,
      'Notificaciones generales',
      description: 'Avisos y novedades de PEDROCARR.',
      importance: Importance.defaultImportance,
    ));
    await androidPlugin?.createNotificationChannel(const AndroidNotificationChannel(
      _travelChannelId,
      'Notificaciones de viajes',
      description: 'Confirmaciones y recordatorios de tus viajes.',
      importance: Importance.high,
    ));

    _initialized = true;
  }

  /// Solicita (una sola vez) el permiso de notificaciones.
  Future<bool> requestPermissions() async {
    final outcome = await PermissionService.instance.requestNotifications();
    return outcome == PermissionOutcome.granted;
  }

  // ── Notificaciones inmediatas ────────────────────────────────────
  /// Notificación general (avisos normales de la app).
  Future<void> notifyGeneral({required String title, required String body}) async {
    final id = _newId();
    await _plugin.show(
      id,
      title,
      body,
      _details(channel: _generalChannelId, importance: Importance.defaultImportance),
    );
    await _record(AppNotificationModel(
      id: '$id',
      title: title,
      body: body,
      type: AppNotificationType.general,
      createdAt: DateTime.now(),
    ));
  }

  /// Confirmación del pasaje: se muestra al confirmarse el pago y se
  /// programa además el recordatorio de 1 día antes del viaje.
  Future<void> notifyTicketConfirmed({
    required String reservationId,
    required String code,
    required String route,
    required DateTime departure,
  }) async {
    final body =
        'Tu reserva $code ($route) quedó confirmada. Te avisaremos 1 día antes de tu viaje.';
    await _plugin.show(
      _baseId(reservationId),
      'Pasaje confirmado',
      body,
      _details(
        channel: _travelChannelId,
        importance: Importance.high,
        bigText: body,
      ),
      payload: 'reservation:$reservationId',
    );
    await _record(AppNotificationModel(
      id: reservationId,
      title: 'Pasaje confirmado',
      body: body,
      type: AppNotificationType.confirmation,
      createdAt: DateTime.now(),
    ));
    await scheduleTravelReminder(
      reservationId: reservationId,
      code: code,
      route: route,
      departure: departure,
    );
  }

  // ── Notificación programada ───────────────────────────────────────
  /// Programa el recordatorio **1 día antes** de la fecha del viaje.
  /// Si faltan menos de 24 horas no se programa (devuelve false).
  /// Es idempotente: reprogramar con el mismo id reemplaza la anterior.
  Future<bool> scheduleTravelReminder({
    required String reservationId,
    required String code,
    required String route,
    required DateTime departure,
  }) async {
    final remindAt =
        departure.subtract(const Duration(days: AppConstants.reminderDaysBeforeTrip));
    if (remindAt.isBefore(DateTime.now())) return false;

    final body =
        'Ruta $route — tu pasaje es el código $code. Llega a la terminal con tiempo.';

    await _plugin.zonedSchedule(
      _reminderId(reservationId),
      'Tu viaje es mañana',
      body,
      tz.TZDateTime.from(remindAt, tz.local),
      _details(channel: _travelChannelId, importance: Importance.high, bigText: body),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: 'reservation:$reservationId',
    );
    if (kDebugMode) {
      debugPrint('Recordatorio programado para $remindAt (reserva $reservationId)');
    }
    return true;
  }

  /// Cancela las notificaciones asociadas a una reserva.
  Future<void> cancelReservationNotifications(String reservationId) async {
    await _plugin.cancel(_baseId(reservationId));
    await _plugin.cancel(_reminderId(reservationId));
  }

  // ── Historial local ───────────────────────────────────────────────
  Future<List<AppNotificationModel>> getHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(StorageKeys.notificationHistory);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        return list
            .whereType<Map>()
            .map((m) => AppNotificationModel.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(StorageKeys.notificationHistory);
  }

  Future<void> _record(AppNotificationModel notification) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final history = await getHistory();
      history.insert(0, notification);
      if (history.length > _maxHistory) {
        history.removeRange(_maxHistory, history.length);
      }
      await prefs.setString(
        StorageKeys.notificationHistory,
        jsonEncode(history.map((n) => n.toJson()).toList()),
      );
    } catch (_) {}
  }

  // ── Tap en la notificación ────────────────────────────────────────
  void _onNotificationTapped(NotificationResponse response) {
    final payload = response.payload;
    if (payload != null && payload.startsWith('reservation:')) {
      final id = payload.substring('reservation:'.length);
      if (id.isNotEmpty) {
        AppNavigator.pushNamedAndRemoveUntil('/home');
        AppNavigator.pushNamed('/reservations/detail', arguments: id);
      }
    }
  }

  // ── Detalles / ids ────────────────────────────────────────────────
  NotificationDetails _details({
    required String channel,
    required Importance importance,
    String? bigText,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        channel == _travelChannelId ? 'Notificaciones de viajes' : 'Notificaciones generales',
        channelDescription: 'Confirmaciones y recordatorios de tus viajes.',
        importance: importance,
        priority: importance == Importance.high ? Priority.high : Priority.defaultPriority,
        styleInformation: bigText != null ? BigTextStyleInformation(bigText) : null,
        color: const Color(0xFF2563EB),
      ),
      iOS: const DarwinNotificationDetails(),
    );
  }

  int _baseId(String reservationId) {
    final id = reservationId.hashCode & 0x7FFFFFFF;
    return id == 0 ? 1 : id;
  }

  int _reminderId(String reservationId) => (_baseId(reservationId) + 1) & 0x7FFFFFFF;

  int _newId() => DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF;
}
