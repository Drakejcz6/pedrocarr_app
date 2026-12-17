import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

/// Resultado posible de una petición de permiso.
enum PermissionOutcome { granted, denied, permanentlyDenied, restricted, serviceDisabled }

/// Encapsulado de permission_handler con textos en español.
class PermissionService {
  PermissionService._();

  static final PermissionService instance = PermissionService._();

  // ── Ubicación (GPS) ───────────────────────────────────────────────
  Future<PermissionOutcome> requestLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return PermissionOutcome.serviceDisabled;
    }
    var status = await Permission.locationWhenInUse.status;
    if (status.isGranted || status.isLimited) return PermissionOutcome.granted;
    status = await Permission.locationWhenInUse.request();
    return _fromStatus(status);
  }

  Future<bool> get locationGranted async {
    final status = await Permission.locationWhenInUse.status;
    return status.isGranted || status.isLimited;
  }

  // ── Cámara (QR del carnet) ────────────────────────────────────────
  Future<PermissionOutcome> requestCamera() async {
    final status = await Permission.camera.request();
    return _fromStatus(status);
  }

  Future<bool> get cameraGranted async {
    final status = await Permission.camera.status;
    return status.isGranted || status.isLimited;
  }

  // ── Notificaciones ────────────────────────────────────────────────
  Future<PermissionOutcome> requestNotifications() async {
    final status = await Permission.notification.request();
    return _fromStatus(status);
  }

  Future<bool> get notificationsGranted async {
    final status = await Permission.notification.status;
    return status.isGranted || status.isLimited;
  }

  // ── Utilidades ────────────────────────────────────────────────────
  Future<bool> openSettings() => openAppSettings();

  PermissionOutcome _fromStatus(PermissionStatus status) {
    if (status.isGranted || status.isLimited) return PermissionOutcome.granted;
    if (status.isPermanentlyDenied) return PermissionOutcome.permanentlyDenied;
    if (status.isRestricted) return PermissionOutcome.restricted;
    return PermissionOutcome.denied;
  }
}

/// Mensaje de justificación para mostrar al usuario según el resultado.
String permissionRationale(PermissionOutcome outcome, {required String feature}) {
  switch (outcome) {
    case PermissionOutcome.granted:
      return '';
    case PermissionOutcome.denied:
      return 'Para usar $feature necesitas aceptar el permiso. Inténtalo de nuevo.';
    case PermissionOutcome.permanentlyDenied:
      return 'El permiso de $feature está bloqueado. Actívalo desde los ajustes del teléfono.';
    case PermissionOutcome.restricted:
      return 'El permiso de $feature está restringido en este dispositivo.';
    case PermissionOutcome.serviceDisabled:
      return 'La ubicación (GPS) está apagada. Actívala para poder rastrear el bus.';
  }
}
