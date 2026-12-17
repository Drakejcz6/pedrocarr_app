/// Claves de almacenamiento persistente (SharedPreferences).
class StorageKeys {
  StorageKeys._();

  static const String token = 'pc_token';
  static const String user = 'pc_user';
  static const String currency = 'pc_currency';
  static const String language = 'pc_language';
  static const String lastLogin = 'pc_last_login';
  static const String notificationHistory = 'pc_notification_history';

  /// Pagos de Transfermóvil pendientes de conciliar (comprobantes locales).
  static const String pendingPayments = 'pc_pending_payments';
}

/// Claves de la caché offline.
class CacheKeys {
  CacheKeys._();

  static const String destinations = 'cache_destinations';
  static const String origins = 'cache_origins';
  static const String banners = 'cache_banners';
  static const String popularDestinations = 'cache_popular_destinations';
  static const String reservations = 'cache_reservations';

  static String searchFor(String requestKey) => 'cache_search_$requestKey';
}

/// Constantes generales de la aplicación.
class AppConstants {
  AppConstants._();

  static const String appName = 'PEDROCARR';
  static const String appVersion = '1.0.0';

  static const int maxPassengers = 6;
  static const int wizardSteps = 5;

  /// Sondeo del estado del pago come2pay.
  static const Duration pollInterval = Duration(seconds: 3);
  static const int maxPollAttempts = 20; // 20 x 3s = 60 segundos máximo

  /// Sincronización offline: cada cuántos minutos se refrescan los datos.
  static const int syncIntervalMinutes = 5;

  /// Días de antelación del recordatorio del viaje.
  static const int reminderDaysBeforeTrip = 1;

  /// Contacto de soporte (ajustable).
  static const String supportEmail = 'soporte@pedrocarr.com';
  static const String supportPhone = '+5350000000';

  // ── Datos de la empresa (pantalla "Datos de la empresa") ──────────
  static const String companyName = 'PedroCarr S.R.L.';
  static const String companyDescription =
      'Transporte interprovincial privado de pasajeros en Cuba con '
      'reservas en línea y atención personalizada.';
  static const String companyAddress =
      'Calle 0 #108, e/ 3ra y 1ra, Miramar, Playa, La Habana';
  static const String companyAddressShort = 'Calle 0 #108, Miramar, Playa';
  static const String companyDistrict = 'Miramar · Playa';
  static const String companySchedule = 'Lun – Dom · 7:00 a.m. – 9:00 p.m.';
  static const String companyPhone = '+53 7 204 8812';
  static const String companyEmail = 'contacto@pedrocarr.com';
  static const String companyWebsiteLabel = 'www.pedrocarr.com';
  static const String companyWebsiteUrl = 'https://www.pedrocarr.com';
  static const String companyFacebookUrl =
      'https://www.facebook.com/pedrocarrcuba';
  static const String companyInstagramUrl =
      'https://www.instagram.com/pedrocarr.cuba';
  static const String companyTiktokUrl = 'https://www.tiktok.com/@pedrocarr';
  static const String companyYoutubeUrl =
      'https://www.youtube.com/@pedrocarrcuba';
}
