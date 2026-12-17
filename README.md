# PEDROCARR — App de reservas de pasajes interprovinciales (Cuba)

Aplicación Flutter para **buscar, reservar y pagar** pasajes de ómnibus
interprovinciales en Cuba, consumiendo la API de PEDROCARR
(`https://api.pedrocarr.com/v1`) y el CMS de contenido de Guajisoft
(banners y datos de contacto).

> **Estado:** en desarrollo. El flujo principal (búsqueda → reserva → pago)
> está implementado contra la API real, PERO la búsqueda online tiene un
> bug crítico conocido (H-01): hoy solo devuelve resultados vía caché
> offline. Hay features parciales y código huérfano, listados más abajo.
> Este README describe el **estado real del código** tras la auditoría del
> 2026-12-17, no aspiraciones ni planes.

---

## Tabla de contenidos

- [Stack](#stack)
- [Estructura del código](#estructura-del-código)
- [Contenido del repositorio](#contenido-del-repositorio)
- [Cómo ejecutar](#cómo-ejecutar)
- [Features](#features)
- [Bugs conocidos](#bugs-conocidos)
- [Configuración de la API](#configuración-de-la-api)
- [Flujos principales](#flujos-principales)
- [Notas sobre el repositorio](#notas-sobre-el-repositorio)
- [Preguntas abiertas](#preguntas-abiertas)
- [Notas de mantenimiento](#notas-de-mantenimiento)

---

## Stack

SDK: `environment.sdk: '>=3.0.0 <4.0.0'`. App version: `1.0.0+1`.

| Paquete | Versión | Uso |
|---|---|---|
| provider | ^6.1.1 | Estado global (ChangeNotifier) |
| dio | ^5.4.0 | Cliente HTTP + interceptores |
| connectivity_plus | ^6.0.3 | Detección de conexión para modo offline |
| shared_preferences | ^2.2.2 | Persistencia de sesión, caché y preferencias |
| flutter_local_notifications | ^17.2.4 | Notificaciones locales + recordatorios |
| timezone | ^0.9.2 | Programación de recordatorios |
| geolocator | ^11.0.0 | Ubicación del usuario para tracking |
| mobile_scanner | ^5.2.3 | Escaneo de QR del carnet (pantalla huérfana, ver H-04) |
| permission_handler | ^11.3.1 | Permisos en runtime |
| android_intent_plus | ^5.3.0 | Apertura nativa de Transfermóvil (Android) |
| cached_network_image | ^3.3.0 | Caché de imágenes remotas |
| url_launcher | ^6.2.2 | URLs externas (Google Maps, QR Transfermóvil) |
| webview_flutter | ^4.8.0 | Checkout Bidaiondo (EUR/USD) |
| flutter_svg | ^2.0.9 | Wordmark vectorial de la marca |
| shimmer | ^3.0.0 | Placeholder de carga |
| google_fonts | ^6.1.0 | Tipografías de Google Fonts |
| intl | ^0.19.0 | Formato de moneda y fecha (es/en) |
| qr_flutter | ^4.1.0 | QR del pasaje en detalle de reserva |

dev_dependencies: `flutter_test` (sdk), `flutter_lints ^4.0.0`.

---

## Estructura del código

`lib/` contiene **117 archivos Dart**:

```
lib/
├── main.dart · app.dart
├── routes/app_routes.dart        # 15 rutas nombradas
├── core/
│   ├── config/         # ApiConfig, AppTheme, AppNavigator (3)
│   ├── constants/      # claves de almacenamiento, poll, recordatorios (1)
│   ├── network/        # DioClient + AuthInterceptor + ErrorInterceptor
│   │                   #   + ApiException (4)
│   ├── storage/        # TokenStorage, SessionManager (2)
│   ├── offline/        # OfflineCache, ConnectivityService, SyncService (3)
│   ├── notifications/  # LocalNotificationsService (1)
│   ├── location/       # GpsService + Haversine (GeoUtils) (2)
│   ├── permissions/    # PermissionService (1)
│   ├── utils/          # validators, formatters, carnet parser, json (6)
│   └── widgets/        # 11 widgets reutilizables (nav pill, toast, botones…)
├── data/
│   ├── models/         # 18 modelos (user, trip, reservation, payment…)
│   ├── services/       # 8 servicios HTTP (auth, catalog, home, search,
│   │                   #   reservation, payment, currency, transfermovil)
│   ├── repositories/   # 6 repositorios con caché offline
│   └── tracking/       # catálogo vial estático de Cuba (1)
└── presentation/
    ├── providers/      # 6 ChangeNotifier (5 registrados en main.dart +
    │                   #   TrackingProvider creado por pantalla)
    ├── widgets/        # 4 pickers (calendario, ubicación, pasajeros,
    │                   #   QR de Transfermóvil)
    └── screens/        # 37 archivos bajo screens/ (pantallas, modales y
                        #   widgets de pantalla: auth, home, búsqueda,
                        #   wizard de 5 pasos, reservas, pago, perfil,
                        #   tracking, contacto, términos…)
```

---

## Contenido del repositorio

**Este repo contiene (203 archivos en `main`):**

- `lib/` — 117 archivos Dart (ver estructura arriba).
- `pubspec.yaml` · `README.md` · `LICENSE` (propietaria) · `.gitignore` ·
  `analysis_options.yaml` (incluye `flutter_lints/flutter.yaml`).
- `android/` — proyecto Android completo: `com.pedrocarr.app`,
  `AndroidManifest.xml` (permisos: INTERNET, ubicación fina y aproximada,
  cámara, notificaciones, arranque al boot), íconos en todas las
  densidades, Gradle.
- `ios/` — proyecto iOS completo: `Runner`, `Podfile`, `Info.plist`,
  `Assets.xcassets` (íconos + launch images).
- `web/` — `index.html`, `manifest.json`, favicon y 4 íconos (2 normales +
  2 maskable).
- `test/` — `widget_test.dart`: prueba de humo única (monta un
  `MaterialApp` con el texto 'PEDROCARR').
- `assets/` — 5 archivos: 3 fondos de onboarding (jpg), `login_hero.jpg` y
  `pedrocarr_wordmark.svg`.

**No contiene:** `build/` (artefactos de compilación, ignorados).

> Corrección respecto al README anterior: el repo SÍ incluye `android/`,
> `ios/`, `web/`, `test/`, `assets/` y `analysis_options.yaml`. Ya no hay
> que regenerar las carpetas de plataforma con `flutter create`.

---

## Cómo ejecutar

1. Requiere Flutter SDK con Dart `>=3.0.0 <4.0.0`.
2. `flutter pub get`
3. `flutter run` — Android/iOS nativos van DIRECTO a
   `https://api.pedrocarr.com/v1`; en web (`kIsWeb`) las peticiones pasan
   por el proxy CORS de Cloudflare Workers
   (`pedrocarr-proxy.drakejc16.workers.dev`) porque la API valida `Origin`.
4. `flutter analyze` — lint con `flutter_lints ^4.0.0`.
5. `flutter test` — solo existe la prueba de humo.

---

## Features

### Funcional (verificado en el código)

- **Sesión persistente**: login `GET /auth/login` con header
  `Authorization: Basic base64(email:password)`; token guardado en
  `SharedPreferences` (vía `TokenStorage`) e inyectado por
  `AuthInterceptor` SIN prefijo "Bearer ". Logout best-effort.
- **Recuperación de contraseña** (flujo oficial de 3 pasos): PIN al correo
  → `POST /auth/validate` (deja logueado) → `PATCH /auth/profile`.
- **Catálogos**: `GET /travel-place` (20 lugares activos; sus ids son los
  `OriginId`/`DestinationId` de `/search-front`) y `GET /landing-place`
  (lugares + provincia para el carrusel del home), con caché offline y
  degradación elegante sin red.
- **Búsqueda offline con caché por consulta**: la misma búsqueda repetida
  sin conexión devuelve los resultados guardados. ⚠️ La búsqueda ONLINE
  está rota: ver bug H-01.
- **Home con contenido del CMS de Guajisoft**: banners
  (`main-banner|banner`, BusinessId 202) y datos de contacto
  (`phones|emails|address|social-media`) replicando las llamadas de la web
  oficial; formulario de contacto vía `POST /contact-mail`.
- **Wizard de reserva de 5 pasos**: viaje → pasajeros (carnet de identidad
  por pasajero) → contacto → términos/pago → revisión. Crea la reserva con
  `POST /reservation-group` (payload exacto del wizard oficial).
- **Pago multi-moneda**: `POST /payment` con sondeo de estado vía
  `GET /payment/check-standby/{id}` (timeout + reintento). CUP → come2pay;
  EUR/USD → checkout Bidaiondo en WebView. Módulo **Transfermóvil**:
  genera referencia `PCAR-p-…`, importe en CUP, QR e intent nativo hacia la
  app de ETECSA (`android_intent_plus`).
- **Notificaciones locales**: confirmación del pasaje y recordatorio
  programado 1 día antes del viaje (`timezone`).
- **Tracking del bus**: `TrackingProvider` con GPS del usuario
  (`geolocator` + Haversine), posición estimada del bus contra el catálogo
  vial estático, velocidad en tiempo real (Δkm/Δt suavizada) y fases del
  viaje (por salir / abordando / en ruta / llegó).
- **Modo offline completo**: banner de conexión, sincronización al
  reconectar y sincronización periódica (`SyncService`).
- **i18n básico es/en** en fechas (intl) + selector de idioma; el header
  `language` viaja en cada petición.

### Presente pero parcial o huérfano

- **Escáner QR del carnet** (`lib/presentation/screens/auth/qr_scanner_screen.dart`
  + `CarnetParser`): SIN ruta en `app_routes.dart` y sin importadores.
  `mobile_scanner` está en pubspec solo para esto.
- **Botón "Continuar con Google"** (login y registro): stub que solo
  muestra un SnackBar.
- **Tipos de viaje "Ida y vuelta" / "Varios destinos"** en la tarjeta de
  búsqueda: la UI existe, pero el payload siempre envía
  `travelType: "oneWayTrip"`; "Varios destinos" solo busca el Tramo 1
  (con aviso al usuario).
- **Conversión de moneda**: implementada (`CurrencyConfigService` con
  `/config/currencyMarketable`), pero cableada solo en la ruta muerta de
  búsqueda: ver bug H-02.

---

## Bugs conocidos

Hallazgos de la auditoría del 2026-12-17 (todos CONFIRMADOS con evidencia
textual del código; fixes pendientes de aprobación).

### H-01 · CRÍTICA · Búsqueda online rota

`lib/data/repositories/search_repository.dart` · `SearchRepository.search`

El flujo real (Home → `SearchProvider.search()` → `SearchRepository`)
hace `_dio.post(ApiConfig.searchFront, data: request.toApiPayload())`.
Ese payload es el que su propia documentación
(`SearchRequestModel.toApiPayload()`) desaconseja: en pruebas contra la
API devolvió `500 WHERE parameter "day" has invalid "undefined" value`.
El payload correcto y verificado en vivo vive en
`SearchService.buildRequestBody()` / `SearchService.search()`, que hoy es
código muerto (el campo `_service` del repositorio nunca se usa).
Consecuencia: sin caché previa, la búsqueda online falla. Además el repo
no filtra los viajes con `contractSegmentPriceByDayId == 0` (no
reservables), filtro que el servicio sí aplica.

### H-02 · ALTA · Sin conversión de moneda en el flujo real — DEPENDE DE H-01

`lib/data/repositories/search_repository.dart`

`/search-front` devuelve los precios SIEMPRE en CUP (verificado en vivo:
con `currency: USD/EUR` en payload o cabecera, `priceAdult` no cambia).
`SearchService.search()` convierte al final con
`CurrencyConfigService.convertTrips()` (tasas de
`/config/currencyMarketable`, base EUR: 1 EUR = 1000 CUP), pero el flujo
real no llama a esa conversión y `TripModel.fromJson` solo etiqueta la
moneda sin convertir el importe. Resultado: una búsqueda en EUR/USD
muestra p. ej. 18000 "EUR". Corregir H-01 (delegar en el servicio)
corrige también este.

### H-03 · ALTA · Niños contados como adultos

`lib/presentation/screens/home/home_search_card.dart` ·
`_pickPassengers`; `lib/data/models/passenger_model.dart` · `toApiPayload`

El picker distingue adultos (12+) de niños (2-11), pero
`setPassengers(result.total)` mezcla ambos en un solo número;
`SearchService.buildRequestBody` pone ese total en `capacity.adults` con
`childrenQuantity: 0` y `children: []`; y el payload de cada pasajero
hardcodea `type`/`typeAge: "adult"` ignorando el `birthDay` que el wizard
sí recoge. Los niños de 2-11 pagan tarifa de adulto y el `priceChild` de
la API jamás se usa.

### H-04 · MEDIA · Registro sin CI, teléfono ni género

`lib/presentation/screens/auth/register_screen.dart` · `_submit`

La UI solo recoge nombre, apellidos, email y contraseña; llama a
`AuthProvider.register()` que rellena `phone`, `documentNumber` y `genre`
con `''`, y `AuthService.register()` los envía vacíos con
`FirstDocumentTypeId: 1` (CI). El wizard de reserva SÍ exige el carnet
por pasajero, y el escáner QR del carnet está huérfano (sin ruta ni
importadores): la infraestructura existe pero no está cableada al
registro.

### H-05 · BAJA · Contradicción de duración del nav (260 vs 280 ms)

`lib/core/widgets/expanding_pill_nav.dart` · `_pillDuration` (260 ms)
vs `lib/core/config/app_theme.dart` · `AppTheme.pillAnimation` (280 ms).

El widget usa 260 ms y su docstring dice 260; `AppTheme.pillAnimation`
(280 ms) es una constante muerta sin usos en `lib/`. Unificar en un solo
valor.

### H-08 · BAJA · `PaymentProvider.checkNow` sin guarda tras dispose

`lib/presentation/providers/payment_provider.dart` · `checkNow`

`checkNow()` puede ejecutar `notifyListeners()` con un `checkStandby` en
vuelo si coincide con el `dispose()`. Riesgo teórico bajo (el provider
vive toda la sesión), pero `TrackingProvider` sí tiene la guarda
`_disposed` y este no.

---

## Configuración de la API

Todo el contrato vive en `lib/core/config/api_config.dart`.

### Endpoints (verificados contra la API real / bundle de la web oficial)

| Endpoint | Método | Uso |
|---|---|---|
| `/auth/login` | GET | Login con header `Authorization: Basic …` (POST responde 404) |
| `/auth/sign-up` | POST | Registro (`{name, lastName, email, username=email, password, clientType:"Web", clientVersion:"2", url, phone, FirstDocumentTypeId, FirstDocumentNumber, genre}`) |
| `/auth/forgot` | GET | Envia PIN al correo (`?email=…`; 404 = usuario no existe) |
| `/auth/send` | POST | Reenvía el PIN (`{value, type:"forgot"}`) |
| `/auth/validate` | POST | Valida el PIN y LOGUEA (`{pin, value, type:"forgot"}`) |
| `/auth/profile` | PATCH | Cambio de contraseña (`{password}`, con token de validate) |
| `/auth/logout` | GET | Cierra sesión en el backend |
| `/profile` | GET | Perfil actual (401 sin token; `POST /auth/me` es ruta fantasma) |
| `/travel-place` | GET | Catálogo de lugares (ids = `OriginId`/`DestinationId`) |
| `/landing-place` | GET | Lugares + `Province` (carrusel del home) |
| `/document-type` | GET | Tipos de documento (CI, Pasaporte…) |
| `/calling-code` | GET | 240 prefijos telefónicos |
| `/search-front` | POST | Búsqueda de viajes (payload oficial en `SearchService`; respuesta en `data.ContractSegmentPriceByDays`; precios SIEMPRE en CUP) |
| `/reservation-group` | POST | Crear reserva (`{Members[], Reservations[], language, Contact, currency, travelType}`) |
| `/reservation-group` | GET | Mis reservas (`order=-updatedAt&limit&offset` + filtros) |
| `/reservation-group/{id}` | GET | Detalle de reserva |
| `/payment` | POST | Crear pago (gateway, ReservationIds, description, currency, paymentMethod, returnUrl; `gatewayType` 81 por defecto) |
| `/payment/check-standby/{id}` | GET | Estado del pago (sondeo) |
| `/bidaiondo-url-cards` | GET | Métodos de pago Bidaiondo (EUR/USD) |
| `/config/currencyMarketable` | GET | Monedas + tasas (público; base EUR: 1 EUR = 1000 CUP, 1 USD = 1 EUR) |
| `/config/term-policies` | GET | Términos y políticas (HTML) |
| `/contact-mail` | POST | Formulario de contacto (el validador exige `.phone`) |
| `/refund-request` | POST | Solicitud de reembolso/cancelación |

Rutas fantasma confirmadas (responden 404): `POST /auth/login`,
`POST /auth/me`, `/banner-front`, `/contact-front`, `origin-front`,
`destination-front`, `/payment-front`.

### Headers base (todas las peticiones)

`Accept: application/json` · `fromWeb: true` · `fromFront: true` ·
`SucursalToken: 1` · `version: 2` · `Origin: https://www.pedrocarr.com`,
más `currency` y `language` inyectados por `AuthInterceptor`. El token de
sesión viaja SIN prefijo "Bearer " (`useBearerPrefix = false`); el header
`Authorization: Basic …` del login no se sobrescribe.

### Entornos

- **Nativo (Android/iOS):** directo a `https://api.pedrocarr.com/v1`.
- **Web:** proxy CORS de Cloudflare Workers
  (`pedrocarr-proxy.drakejc16.workers.dev/v1`) porque la API valida el
  `Origin` del navegador. `useCorsProxy = false` por defecto (solo
  depuración web manual).
- **CMS de contenido:** `apicustomv2.guajiritos.com/v1` (BusinessId 202),
  CDN `cdncustom.guajiritos.com`; imágenes remotas vía proxy
  `www.pedrocarr.com/_img` (host `cdntransporte.wetransp.com`).

### Monedas

Soportadas: EUR, CUP, USD. La API devuelve precios siempre en CUP; la
conversión a EUR/USD es EN EL CLIENTE con `/config/currencyMarketable`.
Regla de pasarela: CUP → come2pay; EUR/USD → Bidaiondo. Transfermóvil
opera en CUP (referencias `PCAR-p-…`).

---

## Flujos principales

1. **Splash → bootstrap**: `main()` inicializa `SharedPreferences`,
   `TokenStorage`, `OfflineCache`, símbolos de fecha es/en, zonas
   horarias, notificaciones y monitor de conexión;
   `AppDataProvider.bootstrap()` registra las tareas de sincronización y
   arranca la escucha de red (sync al reconectar + periódica).
2. **Auth**: login Basic → token persistente; registro `sign-up`;
   recuperación en 3 pasos (PIN → validate → nueva contraseña); logout
   best-effort.
3. **Home**: banners y contacto del CMS + tarjeta de búsqueda (origen,
   destino, fecha, adultos/niños) con caché de catálogos offline.
4. **Búsqueda** → resultados → selección de viaje (⚠️ hoy online roto,
   H-01/H-02) → **wizard de 5 pasos** (viaje → pasajeros con CI →
   contacto → términos/pago → revisión) → `POST /reservation-group`.
5. **Pago**: `POST /payment` → come2pay (CUP) / Bidaiondo WebView
   (EUR/USD) / Transfermóvil (QR + intent nativo, CUP) → sondeo
   `check-standby` hasta confirmar o agotar intentos → notificación de
   pasaje confirmado → voucher con QR.
6. **Mis reservas** → detalle (QR del pasaje) → **tracking** del bus con
   GPS del usuario, ruta estática y fases del viaje.
7. **Offline**: catálogos y última búsqueda desde caché; banner de estado;
   sincronización automática al volver la conexión.

---

## Notas sobre el repositorio

- **LICENSE propietaria** © 2026 Julio Cesar Drake Gonzalez. Todos los
  derechos reservados; prohibida cualquier reproducción, distribución o
  modificación sin permiso escrito del titular.
- `analysis_options.yaml` incluye `flutter_lints ^4.0.0` y excluye
  `build/**`.
- `test/` contiene SOLO una prueba de humo: no hay suite real de unit ni
  widget tests.
- Permisos declarados en `AndroidManifest.xml`: INTERNET, ubicación fina
  y aproximada, cámara, notificaciones y arranque al boot.
- **Alcance de la auditoría (2026-12-17):** se leyeron a fondo ~35 de los
  117 archivos de `lib/` (los flujos críticos: búsqueda, auth, reservas,
  pago, tracking, offline, red). El resto de pantallas y widgets no fue
  auditado línea a línea.

---

## Preguntas abiertas

1. ¿El backend acepta niños reales en `capacity.children` con edades?
   El payload canónico los contempla, pero la app nunca los envía (H-03)
   y no hay evidencia en vivo de esa rama.
2. ¿El registro debe exigir CI, teléfono y género (como el wizard de
   reserva sí hace por pasajero), o se retiran del payload de `sign-up`?
3. ¿Cuál es la duración correcta del nav píldora: 260 ms (widget,
   diseño Stitch) o 280 ms (`AppTheme.pillAnimation`, constante muerta)?
4. ¿Se cablea el escáner QR del carnet (`qr_scanner_screen.dart`) al
   registro/perfil, o se elimina junto con `mobile_scanner` de pubspec?
5. Los botones de Google (login/registro): ¿se implementan o se retiran?
6. ¿Se implementa "ida y vuelta" y "varios destinos" de verdad, o se
   retira la UI hasta que el backend soporte `travelType` distinto de
   `oneWayTrip`?

---

## Notas de mantenimiento

- **2026-12-17** — README regenerado íntegro. El anterior quedó TRUNCADO
  en la línea 96 (terminaba a mitad de un bloque bash) y describía un
  estado del repo que ya no existía: afirmaba que NO contenía `android/`,
  `ios/`, `web/`, `test/`, `assets/` ni `analysis_options.yaml`, cuando
  `main` (commit `896ecd0`) ya los incluye — 203 archivos rastreados.
  Se completan todas las secciones prometidas en la tabla de contenidos
  del README anterior y se añade "Contenido del repositorio".
- La lista de bugs conocidos proviene de la auditoría de Fases 0-1 del
  2026-12-17 (hallazgos H-01…H-08 con evidencia textual; H-06 era el
  propio README truncado, corregido con esta regeneración). Los fixes
  están pendientes de aprobación y aún NO están aplicados al código.
- `flutter analyze` y `flutter test` NO fueron ejecutados durante la
  auditoría (entorno sin SDK de Flutter); ejecutarlos antes de aceptar
  cualquier fix.
