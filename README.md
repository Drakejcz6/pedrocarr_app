# PEDROCARR — App de reservas de pasajes interprovinciales (Cuba)

Aplicación Flutter para **buscar, reservar y pagar** pasajes de ómnibus
interprovinciales en Cuba, consumiendo la API de PEDROCARR
(`https://api.pedrocarr.com/v1`) y el CMS de contenido de Guajisoft
(banners y datos de contacto).

> **Estado:** en desarrollo activo. El flujo principal (búsqueda → reserva →
> pago) está implementado contra la API real y operativo; los hallazgos
> H-01…H-06 y H-08 de la auditoría del 2026-12-17 están **corregidos** (ver
> «Bugs corregidos»). Quedan features parciales y código huérfano, listados
> más abajo. Este README describe el **estado real del código**, no
> aspiraciones ni planes.

---

## Tabla de contenidos

- [Stack](#stack)
- [Estructura del código](#estructura-del-código)
- [Contenido del repositorio](#contenido-del-repositorio)
- [Cómo ejecutar](#cómo-ejecutar)
- [Features](#features)
- [Bugs corregidos (auditoría 2026-12-17)](#bugs-corregidos-auditoría-2026-12-17)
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
| mobile_scanner | ^5.2.3 | Escaneo del QR del carnet en el registro (con entrada manual en web) |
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
- **Registro completo**: nombre, apellidos, **carnet de identidad**
  (11 dígitos + fecha de nacimiento plausible validada con
  `CarnetParser.birthDateFromCi`), **teléfono cubano** (`Validators.cubanPhone`),
  **género** (chips Femenino/Masculino), correo y contraseña. `POST /auth/sign-up`
  recibe `phone`, `FirstDocumentNumber` y `genre` reales (antes iban vacíos).
  El campo CI tiene un botón de **escaneo QR del carnet** que rellena CI
  (y nombre/apellidos si vienen en el QR y están vacíos); en web cae a
  entrada manual.
- **Recuperación de contraseña** (flujo oficial de 3 pasos): PIN al correo
  → `POST /auth/validate` (deja logueado) → `PATCH /auth/profile`.
- **Catálogos**: `GET /travel-place` (20 lugares activos; sus ids son los
  `OriginId`/`DestinationId` de `/search-front`) y `GET /landing-place`
  (lugares + provincia para el carrusel del home), con caché offline y
  degradación elegante sin red.
- **Búsqueda online y offline**: online delega en `SearchService` con el
  payload oficial verificado en vivo, filtra los viajes no reservables
  (`contractSegmentPriceByDayId == 0`) y **convierte la moneda** con
  `/config/currencyMarketable` (base EUR: 1 EUR = 1000 CUP). Offline: la
  misma búsqueda repetida sin conexión devuelve los resultados guardados
  en caché.
- **Pasajeros adultos/niños con edades**: el picker del home separa
  adultos (12+) de niños (2-11) con su edad; `/search-front` recibe
  `capacity.adults` + `capacity.children` (un `{age}` por niño) y la
  tarifa mostrada es la real del grupo (`priceAdult`/`priceChild`). En el
  wizard, cada pasajero viaja con `typeAge` adult/child según su fecha de
  nacimiento (pre-rellenada desde el CI) y la revisión final totaliza con
  `totalPriceForGroup(adults, children)`.
- **Home con contenido del CMS de Guajisoft**: banners
  (`main-banner|banner`, BusinessId 202) y datos de contacto
  (`phones|emails|address|social-media`) replicando las llamadas de la web
  oficial; formulario de contacto vía `POST /contact-mail`.
- **Wizard de reserva de 5 pasos**: viaje → pasajeros (carnet de identidad
  por pasajero, con fecha de nacimiento pre-rellenada desde el CI) →
  contacto → términos/pago → revisión (desglose de tarifa adulto/niño).
  Crea la reserva con `POST /reservation-group` (payload exacto del wizard
  oficial).
- **Pago multi-moneda**: `POST /payment` con sondeo de estado vía
  `GET /payment/check-standby/{id}` (timeout + reintento, con guarda
  `_disposed` para no notificar tras el `dispose()` del provider). CUP →
  come2pay; EUR/USD → checkout Bidaiondo en WebView. Módulo
  **Transfermóvil**: genera referencia `PCAR-p-…`, importe en CUP, QR e
  intent nativo hacia la app de ETECSA (`android_intent_plus`).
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
- **Perfil y ajustes** (diseño Stitch `perfil.html`, tema oscuro): hoja con
  esquinas redondeadas superpuesta al header navy, secciones CUENTA /
  PREFERENCIAS / INFORMACIÓN Y AYUDA / APLICACIÓN. Cambio de contraseña
  (`/auth/forgot` → `/auth/validate` → `/auth/profile`), idioma y moneda
  persistidos en `AuthProvider`, "Destinos" y "Términos" enlazados,
  "Privacidad" abre los ajustes del sistema y cierre de sesión con
  confirmación.

### Presente pero parcial o huérfano

- **Tipos de viaje "Ida y vuelta" / "Varios destinos"** en la tarjeta de
  búsqueda: la UI existe, pero el payload siempre envía
  `travelType: "oneWayTrip"`; "Varios destinos" solo busca el Tramo 1
  (con aviso al usuario).
- **Perfil: filas de muestra del mockup** — "Mis datos", "Pasajeros
  frecuentes" (badge "2"), "Guía para reservar" ("5 pasos"), "Tarifas"
  (badge "EUR"), "Preguntas frecuentes", "Política de Privacidad" y el
  botón de editar perfil son stubs de SnackBar; esos valores vienen del
  mockup, no de la API. "Contacto" y "Datos de la empresa" no aparecen
  en el mockup (`perfil.html`) pero se conservan porque el perfil es su
  único punto de entrada.

---

## Bugs corregidos (auditoría 2026-12-17)

Hallazgos de la auditoría del 2026-12-17 (evidencia textual en el historial
de esa fecha). Los hallazgos **H-01…H-06 y H-08 están corregidos**:

| ID | Sev | Hallazgo | Corrección | Commit |
|---|---|---|---|---|
| H-01 | CRÍTICA | Búsqueda online rota: `SearchRepository` usaba `SearchRequestModel.toApiPayload()` (la API respondía `500 … "day" … "undefined"`) en vez del payload oficial | `SearchRepository.search` delega en `SearchService.search` (payload verificado en vivo) y guarda caché best-effort | `e548edd` + `21cb8dc` |
| H-02 | ALTA | Sin conversión de moneda en el flujo real (precios CUP etiquetados como EUR/USD) | `CurrencyConfigService.convertTrips()` corre dentro del flujo real vía `SearchService` | `21cb8dc` |
| H-03 | ALTA | Niños contados y tarifados como adultos (búsqueda y wizard) | Picker con `adults` + `childrenAges`; payload `capacity.children` con `{age}` por niño; `typeAge`/`technicalTypeAge` adult/child por pasajero; fecha de nacimiento pre-rellenada desde el CI; total del grupo con `totalPriceForGroup(adults, children)` en el paso 5 | `70b6e47` + `1ffbd0e` |
| H-04 | MEDIA | Registro sin CI, teléfono ni género (enviados vacíos al `sign-up`) | Formulario de 8 campos: CI validado (`Validators.ci` + fecha plausible de `CarnetParser`), teléfono cubano y género en chips; `_submit` envía `phone`, `documentNumber`, `genre` | junto a este README |
| H-05 | BAJA | Duración del nav píldora duplicada (widget 260 ms vs `AppTheme.pillAnimation` 280 ms) | `AppTheme.pillAnimation = 260 ms` como única fuente de verdad; el widget la referencia | `7fcde96` |
| H-06 | BAJA | README anterior truncado en la línea 96 | README regenerado íntegro | `00f216f` |
| H-08 | BAJA | `PaymentProvider.checkNow` podía ejecutar `notifyListeners()` tras `dispose()` | Guarda `_disposed` con `return` tras el `await` (mismo patrón que `TrackingProvider`) | junto a este README |

> Nota: el mensaje del commit `1ffbd0e` dice «fix(H-04)», pero corrige la
> mitad de búsqueda del hallazgo H-03 (niños con su edad en
> `/search-front` y tarifa real del grupo); el fix H-04 real —el registro—
> es el que llega junto a esta actualización del README.

---

## Configuración de la API

Todo el contrato vive en `lib/core/config/api_config.dart`.

### Endpoints (verificados contra la API real / bundle de la web oficial)

| Endpoint | Método | Uso |
|---|---|---|
| `/auth/login` | GET | Login con header `Authorization: Basic …` (POST responde 404) |
| `/auth/login-google` | POST | Login con Google (la web oficial lo usa; la app aún NO — botón retirado, decisión B1). Body vacío + headers `Authorization: Basic <idToken de Google>` y `sucursalToken`; respuesta con la misma forma que `/auth/login`. Verificado en vivo: 401 «Invalid Google token» con token inválido |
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
| `/search-front` | POST | Búsqueda de viajes (payload oficial en `SearchService`: `capacity.adults` + `capacity.children` con edades; respuesta en `data.ContractSegmentPriceByDays`; precios SIEMPRE en CUP) |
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
conversión a EUR/USD es EN EL CLIENTE con `/config/currencyMarketable`
(cableada en el flujo real de búsqueda desde el fix H-02). Regla de
pasarela: CUP → come2pay; EUR/USD → Bidaiondo. Transfermóvil opera en CUP
(referencias `PCAR-p-…`).

---

## Flujos principales

1. **Splash → bootstrap**: `main()` inicializa `SharedPreferences`,
   `TokenStorage`, `OfflineCache`, símbolos de fecha es/en, zonas
   horarias, notificaciones y monitor de conexión;
   `AppDataProvider.bootstrap()` registra las tareas de sincronización y
   arranca la escucha de red (sync al reconectar + periódica).
2. **Auth**: login Basic → token persistente; registro `sign-up` con CI,
   teléfono y género; recuperación en 3 pasos (PIN → validate → nueva
   contraseña); logout best-effort.
3. **Home**: banners y contacto del CMS + tarjeta de búsqueda (origen,
   destino, fecha, adultos/niños con edades) con caché de catálogos
   offline.
4. **Búsqueda** (online con payload oficial; offline desde caché) →
   resultados (solo viajes reservables, moneda convertida) → selección de
   viaje con tarifa real del grupo → **wizard de 5 pasos** (viaje →
   pasajeros con CI → contacto → términos/pago → revisión) →
   `POST /reservation-group`.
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

1. **Tarifa de niños en vivo**: la app ya envía `capacity.children` con
   edades y `typeAge` adult/child por pasajero (fix H-03); falta
   confirmación en vivo de que el backend tarifica con `priceChild` al
   crear la reserva (`POST /reservation-group`).
2. **"Ida y vuelta" / "Varios destinos"**: la UI existe pero el payload
   siempre envía `travelType: "oneWayTrip"`. ¿Se implementa de verdad o se
   retira la UI hasta que el backend soporte otros valores?

---

## Notas de mantenimiento

- **2026-12-17 (5.ª actualización)** — Rediseño de `profile_screen.dart`
  según el mockup `perfil.html` (Stitch, tema oscuro): hoja
  `surface-container` con esquinas superiores de 24 px superpuesta 24 px
  al header navy (el `-mt-6` del mockup, vía `Transform.translate`), logo
  real `PedrocarrLogo` (mismo path SVG de la "P" del mockup) en lugar del
  icono de bus, glow azul en el avatar, iconos de INFORMACIÓN Y AYUDA y
  APLICACIÓN en gris `on-surface-secondary` (azul `link` solo en CUENTA y
  PREFERENCIAS), separadores a todo el ancho (antes con sangría de 56 px),
  filas de 52 px, "Actualizaciones de la aplicación", logout en
  `rose-300` (#FDA4AF) y espaciados `gap-lg`. Cambios funcionales: el
  botón "volver" regresa a la pestaña Inicio (nuevo parámetro `onGoToTab`,
  cableado en `home_shell.dart`; el perfil es pestaña, no ruta apilada),
  "Destinos" navega de verdad a la pantalla de destinos (antes SnackBar)
  con contador real y "Privacidad" abre los ajustes del sistema.
  Limpieza: se retira la fila "Notificaciones" (la campana del Inicio ya
  abre el mismo historial) junto a ~180 líneas de código muerto que
  arrastraba (`_onNotificationSwitch`, `_sendTestNotification`,
  `_refreshNotifications` y `_notifEnabled` no se usaban en el build);
  la pantalla pasa de `StatefulWidget` (sin estado real) a
  `StatelessWidget`. `flutter analyze`/`flutter test` siguen sin poder
  ejecutarse en el entorno de auditoría (sin SDK): ejecutarlos antes de
  pushear.
- **2026-12-17 (4.ª actualización)** — Decisión B1: se retira el botón
  "Continuar con Google" (y su divider "o continúa con") del login y del
  registro; era un stub que solo mostraba un SnackBar. El backend SÍ
  soporta el flujo — `POST /auth/login-google` verificado en vivo (401 con
  token inválido) y usado por la web oficial. Para implementarlo más
  adelante, solo hace falta: dependencia `google_sign_in` + método
  `loginWithGoogle` en `AuthService` (POST con body vacío, headers
  `Authorization: Basic <idToken>` y `sucursalToken`, respuesta igual que
  `/auth/login`, reutiliza `AuthResponseModel`) + re-añadir el botón. Requisito
  previo de consola: cliente OAuth Android para `com.pedrocarr.app` (con el
  SHA-1 de la firma) en el proyecto de Google Cloud de la plataforma
  (client_id web `567618325392-uero21u2jqjvirghs8h2i3j1gc3piq5f.apps.googleusercontent.com`,
  público en el bundle de la web) — accesible solo vía Guajisoft/wetransp.
- **2026-12-17 (3.ª actualización)** — Decisión A1 de la auditoría: el
  escáner QR del carnet (`qr_scanner_screen.dart`) deja de ser código
  huérfano y se cablea al registro — botón de escaneo en el campo CI que
  rellena CI (+ nombre/apellidos si vienen en el QR y los campos están
  vacíos). En web el escáner cae automáticamente a entrada manual.
- **2026-12-17 (2.ª actualización)** — Se aplican los fixes de la
  auditoría y este README se actualiza para reflejarlos. Ya estaban en
  `main`: H-01/H-02 (búsqueda online + conversión de moneda) en `e548edd`
  + `21cb8dc`; H-03 (niños como adultos, en wizard y búsqueda) en
  `70b6e47` + `1ffbd0e`; H-05 (nav píldora unificado a 260 ms) en
  `7fcde96`; H-06 (README truncado) en `00f216f`. Con esta entrega se
  añaden H-04 (registro con CI/teléfono/género) y H-08 (guarda `_disposed`
  en `PaymentProvider.checkNow`), y la sección «Bugs conocidos» pasa a
  «Bugs corregidos». `flutter analyze` y `flutter test` NO se ejecutaron en
  el entorno de auditoría (sin SDK de Flutter): ejecutarlos antes de
  pushear.
- **2026-12-17** — README regenerado íntegro. El anterior quedó TRUNCADO
  en la línea 96 (terminaba a mitad de un bloque bash) y describía un
  estado del repo que ya no existía: afirmaba que NO contenía `android/`,
  `ios/`, `web/`, `test/`, `assets/` ni `analysis_options.yaml`, cuando
  `main` (commit `896ecd0`) ya los incluye — 203 archivos rastreados.
  Se completan todas las secciones prometidas en la tabla de contenidos
  del README anterior y se añade "Contenido del repositorio".
- La lista de bugs conocidos proviene de la auditoría de Fases 0-1 del
  2026-12-17 (hallazgos H-01…H-08 con evidencia textual; H-06 era el
  propio README truncado, corregido con esta regeneración). En el momento
  de escribir esa entrada los fixes estaban pendientes de aprobación;
  quedaron aplicados en la 2.ª actualización de esta misma fecha (ver
  arriba).
- `flutter analyze` y `flutter test` NO fueron ejecutados durante la
  auditoría (entorno sin SDK de Flutter); ejecutarlos antes de aceptar
  cualquier fix.
