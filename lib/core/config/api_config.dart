import 'package:flutter/foundation.dart' show kIsWeb;

/// Configuración central de la API de PEDROCARR.
///
/// Todos los endpoints, headers y constantes del backend están definidos
/// aquí para que cualquier ajuste del servidor requiera tocar un solo archivo.
///
/// ── Entorno de Desarrollo (Proxy CORS) ──────────────────────────────────
/// Para desarrollo en emuladores web (FlutterLab, etc.) se usa un proxy
/// de Cloudflare Workers que evita errores de CORS:
/// - Proxy: `https://pedrocarr-proxy.drakejc16.workers.dev/v1/`
/// - API real: `https://api.pedrocarr.com/v1`
///
/// La API valida `Origin` en el servidor (solo acepta pedrocarr.com):
/// en Android/iOS se conecta DIRECTO a la API real (nativo no tiene CORS
/// y el header `Origin` del sitio oficial viaja en cada petición); en web
/// el navegador impone su propio Origin y se enruta por el proxy.
/// `useCorsProxy = true` fuerza el proxy en todas las plataformas.
class ApiConfig {
  ApiConfig._();

  // ── Configuración de Entorno ────────────────────────────────────────────

  /// `true` = fuerza el proxy CORS en todas las plataformas (solo
  /// depuración web manual). En web (`kIsWeb`) el proxy se usa siempre.
  static const bool useCorsProxy = false;

  // ── Base URLs ───────────────────────────────────────────────────────────

  /// API directa de PEDROCARR (producción)
  static const String _apiBaseUrl = 'https://api.pedrocarr.com/v1';

  /// Proxy CORS para desarrollo (Cloudflare Workers)
  static const String _proxyBaseUrl =
      'https://pedrocarr-proxy.drakejc16.workers.dev/v1';

  /// URL base activa según la plataforma: web → proxy CORS (el navegador
  /// impone un Origin ajeno que la API rechaza); nativo → API directa.
  static String get baseUrl => useCorsProxy || kIsWeb
      ? _proxyBaseUrl
      : _apiBaseUrl;

  // ── Headers estáticos (exigidos por el backend) ─────────────────────────

  /// El token viaja SIN el prefijo "Bearer ". Cambiar a true si el
  /// backend lo exige en el futuro.
  static const bool useBearerPrefix = false;
  static const int sucursalToken = 1;

  /// Versión del contrato de API y Origin que envía la web oficial en
  /// TODAS sus llamadas.
  static const String apiVersion = '2';
  static const String origin = 'https://www.pedrocarr.com';

  static Map<String, String> baseHeaders() => <String, String>{
        'Accept': 'application/json',
        'fromWeb': 'true',
        'fromFront': 'true',
        'SucursalToken': '$sucursalToken',
        'version': apiVersion,
        'Origin': origin,
      };

  // ── CMS de contenido (banners, contacto, FAQ) ───────────────────────────

  /// API de contenido multi-inquilino que consume la web oficial para
  /// banners y datos de contacto. Negocio PEDROCARR: BusinessId 202.
  static const String cmsBaseUrl = 'https://apicustomv2.guajiritos.com/v1';
  static const String cmsBusinessId = '202';
  static const String cmsSectionType = '/front/section-type';

  /// CDN del contenido del CMS (imágenes de banners, logos).
  static const String cmsCdnBase = 'https://cdncustom.guajiritos.com';

  /// Secciones del CMS que usa la web oficial de PEDROCARR.
  static const List<String> cmsBannerCodes = <String>['main-banner', 'banner'];
  static const List<String> cmsContactCodes = <String>[
    'phones',
    'emails',
    'address',
    'social-media',
  ];

  // ── Proxy de imágenes del CDN ───────────────────────────────────────────

  static const String imageProxyBase = 'https://www.pedrocarr.com/_img';
  static const String cdnHost = 'cdntransporte.wetransp.com';

  // ── Pago (multi-moneda) ─────────────────────────────────────────────────

  /// URL a la que vuelve el usuario tras pagar.
  static const String paymentReturnUrl =
      'https://www.pedrocarr.com/my-reservations';

  /// Pasarelas del backend.
  static const String gatewayCome2pay = 'come2pay';
  static const String gatewayBidaiondo = 'bidaiondo';

  /// Descripción exacta que el sitio web oficial envía al crear el pago.
  static const String paymentDescription = 'Pago de reserva mediante pasarela';

  /// `gatewayType` por defecto del formulario de pago del sitio oficial.
  static const int paymentGatewayType = 81;

  /// Moneda base del negocio PEDROCARR (1 EUR = 1000 CUP).
  static const String defaultCurrency = 'EUR';

  /// Todas las monedas que puede mover el tenant PEDROCARR.
  static const List<String> supportedCurrencies = <String>['EUR', 'CUP', 'USD'];

  // ── Timeouts ────────────────────────────────────────────────────────────

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 20);

  // ── Endpoints de Autenticación ──────────────────────────────────────────

  /// Login: `GET /auth/login` con header `Authorization: Basic base64(email:password)`
  static const String login = '/auth/login';

  /// Registro: `POST /auth/sign-up` con payload oficial
  static const String register = '/auth/sign-up';

  /// Recuperar contraseña (legacy): `GET /auth/forgot?email=...`
  static const String forgotPassword = '/auth/forgot';

  /// Cerrar sesión: `GET /auth/logout`
  static const String logout = '/auth/logout';

  /// Perfil del usuario: `GET /profile` (requiere token)
  static const String profile = '/profile';

  /// ✅ Enviar/reenviar el código PIN: `POST /auth/send` con
  /// `{value: "<email>", type: "forgot"}` (verificado en vivo:
  /// el validador exige `.value`).
  static const String sendPinCode = '/auth/send';

  /// ✅ Validar el código PIN: `POST /auth/validate` con
  /// `{pin, value: "<email>", type: "forgot"}`. Responde
  /// `{data: {profile, Authorization}}` (sesión iniciada).
  static const String validatePinCode = '/auth/validate';

  /// ✅ Actualizar el perfil/contraseña: `PATCH /auth/profile`
  /// con `{password}` usando el token devuelto por /auth/validate.
  static const String updateProfile = '/auth/profile';

  // ── Endpoints de Catálogos ──────────────────────────────────────────────

  /// Catálogo de lugares (travel-place): los ids son los OriginId/DestinationId
  static const String travelPlace = '/travel-place';

  /// Lugares + Province para el home
  static const String landingPlace = '/landing-place';

  /// Tipos de documento (Pasaporte, CI, etc.)
  static const String documentTypes = '/document-type';

  /// Prefijos telefónicos internacionales (240 códigos)
  static const String callingCodes = '/calling-code';

  // ── Endpoints de Búsqueda y Reservas ────────────────────────────────────

  /// Búsqueda de rutas y horarios
  static const String searchFront = '/search-front';

  /// ── Endpoints de Reservas (grupo de reservas, formato oficial) ──────

  /// Crear reserva: `POST /reservation-group` con el payload oficial
  /// `{Members[], Reservations[], language, Contact, currency, travelType}`
  /// (verificado contra el bundle de www.pedrocarr.com: la respuesta trae
  /// `data.ReservationGroupId` + `data.ReservationIds`).
  static const String reservations = '/reservation-group';

  /// Miembro de grupo de reserva
  static const String reservationGroupMember = '/reservation-group-member';

  /// Mis reservas: `GET /reservation-group?order=-updatedAt&limit&offset`
  /// (+ filtros `filter[$and][status]=...` en la sintaxis del SaaS).
  static const String myReservations = '/reservation-group';

  /// Detalle de reserva: `GET /reservation-group/{id}`
  static String reservationDetail(String id) => '/reservation-group/$id';

  // ── Endpoints de Pago ───────────────────────────────────────────────────

  /// Crear pago: `POST /payment` con el payload exacto del sitio oficial
  /// (gateway, ReservationIds, description, currency, paymentMethod,
  /// returnUrl en el body para come2pay, gatewayType/amex para Bidaiondo).
  /// La web oficial NO usa `/payment-front`: usa `POST /payment`.
  static const String paymentFront = '/payment';

  /// Verificar estado de pago: `GET /payment/check-standby/{id}`
  static String checkStandby(String id) => '/payment/check-standby/$id';

  /// Métodos de pago aceptados por Bidaiondo (EUR/USD)
  static const String bidaiondoUrlCards = '/bidaiondo-url-cards';

  // ── Endpoints de Configuración ──────────────────────────────────────────

  /// Monedas comerciables + tasas de cambio (público, no requiere token)
  static const String currencyMarketable = '/config/currencyMarketable';

  /// Términos y políticas en HTML
  static const String termPolicies = '/config/term-policies';

  // ── Endpoints de Contacto y Soporte ─────────────────────────────────────

  /// Formulario de contacto: `POST /contact-mail` (requiere `.phone`)
  static const String contactMail = '/contact-mail';

  /// Solicitud de reembolso/cancelación: `POST /refund-request`
  static const String refundRequest = '/refund-request';

  // ── Utilidades ──────────────────────────────────────────────────────────

  /// Construye la URL completa para un endpoint
  static String buildUrl(String endpoint) {
    final normalizedEndpoint =
        endpoint.startsWith('/') ? endpoint : '/$endpoint';
    return '$baseUrl$normalizedEndpoint';
  }

  /// Construye la URL completa para el CMS
  static String buildCmsUrl(String endpoint) {
    final normalizedEndpoint =
        endpoint.startsWith('/') ? endpoint : '/$endpoint';
    return '$cmsBaseUrl$normalizedEndpoint';
  }
}
