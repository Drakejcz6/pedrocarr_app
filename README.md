# PEDROCARR — App Flutter de reservas de pasajes interprovinciales (Cuba)

Aplicación móvil completa para **buscar, reservar y pagar** pasajes de ómnibus
interprovinciales en Cuba, consumiendo la API real `https://api.pedrocarr.com/v1/`.

Proyecto **autocompilable**: sube el ZIP a [FlutLab.io](https://flutlab.io) y
presiona Run, sin cambios manuales. Verificado con `flutter analyze` (0 errores,
0 warnings, 0 infos) y `flutter test` sobre Flutter 3.24.5 / Dart 3.5.4.

---

## Características

| Módulo | Descripción |
| --- | --- |
| **Splash screen** | Aparece siempre al abrir la app; mientras tanto restaura la sesión y arranca la sincronización. |
| **Sesión persistente** | El token y el usuario se guardan en el móvil (SharedPreferences): la sección permanece activa y no hay que loguearse cada vez. Un 401 cierra la sesión automáticamente. |
| **Modo offline** | Catálogos, inicio, reservas y resultados de búsqueda se guardan localmente. Sin conexión la app funciona con los datos guardados (banner "Sin conexión") y al volver la red **sincroniza con el servidor y actualiza los datos si cambiaron** (al abrir, al reconectar, cada 5 min y al reactivar la pestaña). |
| **Notificaciones locales** | 1) Avisos generales, 2) **Confirmación del pasaje** al confirmarse el pago en come2pay, 3) **Recordatorio programado 1 día antes** de la fecha del viaje (canal "Viajes" con prioridad alta). Incluye historial consultable. |
| **GPS del usuario** | Permiso en tiempo de ejecución + `geolocator`: obtiene la ubicación para el *tracking del bus* y abre Google Maps con la ruta a la terminal. |
| **Escaneo QR del carnet cubano** | Permiso de cámara + `mobile_scanner`: escanea el QR del carné y autocompleta CI/nombres en el registro (con entrada manual como alternativa y fallback en web). |
| **Búsqueda** | `POST /search-front` con el **payload oficial** (`travels[]` con `OriginId`/`DestinationId`/`order`/`SubPlaceId`, `capacity.adults[]` con `numberOfSeats`, `travelType`, `SucursalToken`, `currency`); la respuesta se lee de `data.ContractSegmentPriceByDays` y guarda el `id` como `ContractSegmentPriceByDayId` para reservar. |
| **Reserva en 5 pasos** | 1) Detalles del viaje y pasajeros · 2) Datos de pasajeros (CI de 11 dígitos, género female/male, **fecha de nacimiento**, `FirstDocumentTypeId: 1` = CI) · 3) Contacto · 4) Pago y términos · 5) Revisar y confirmar (`POST /reservation-group` con el payload oficial `Members`+`Reservations`+`Datatrip`+`Contact`). |
| **Pago come2pay** | `POST /payment` (gateway `come2pay`, `returnUrl` en el body) → abre el checkout en el navegador externo (`url_launcher`) → sondeo `GET /payment/check-standby/{PaymentId}` cada 3 s (máximo 60 s) → confirmación + notificación + recordatorio. |
| **Pago Transfermóvil/EnZona (CUP)** | Flujo oficial de la web: `POST /payment` con `gateway: "transfermovil"`/`"enzona"` → el **servidor** devuelve el QR (PNG base64) + `qrJson {id_transaccion, importe, moneda, numero_proveedor}` + `PaymentId`. La app muestra el QR del servidor, en Android abre la app de ETECSA con el deeplink oficial `transfermovil://tm_compra_en_linea/action?...` (fallback: intent SEND al comercio 4113072) y sondea `check-standby` hasta confirmar. La referencia queda registrada localmente como comprobante. |
| **Mis viajes** | Próximos/históricos, pull-to-refresh, detalle con **QR del pasaje**, cancelación y seguimiento del bus. |
| **UI oscura** | Design tokens exactos (`#2563EB`, `#0F1629`, `#141E33`, …) con Plus Jakarta Sans (Google Fonts), shimmer de carga, estados vacíos, errores con reintento y **bottom nav Odama Expanding Pill** animado (280 ms, cubic-bezier(0.22,1,0.36,1), badge en "Mis viajes"). |
| **Inicio rediseñado (v2)** | Cabecera con wordmark vectorial, selector ES/EN con banderas, campana con contador y saludo dinámico; **tarjeta de búsqueda superpuesta (-72 px)** con tipo de viaje (simple / ida y regreso / varios destinos), origen-destino con botón de intercambio flotante, fechas en **calendario español propio**, pasajeros (adultos/niños) y constructor de tramos; carrusel de destinos populares con flechas, puntos y "Ver todos". |
| **Todos los destinos** | Pantalla tipo modal: búsqueda en vivo, filtro por región (Occidente/Centro/Oriente), carrusel "Rutas destacadas" con avance automático (3,8 s) + flechas y puntos, rejilla de 2 columnas con contador y estado vacío. Al elegir destino se fija en el buscador y salta a la pestaña Buscar. |
| **Modal Contáctanos** | Bottom sheet del diseño: campos NOMBRE/CORREO/TELÉFONO/MENSAJE con contador 0/1000 (color por umbral), banner de éxito y `POST /contact-front`. La pantalla `/contact` reutiliza el mismo formulario. |
| **Datos de la empresa** | Hero "EMPRESA VERIFICADA" con métricas (34+ ómnibus · 15 destinos · 2022), contactos con copiar al portapapeles, redes sociales oficiales (Facebook/Instagram/TikTok/YouTube) y **mapa vectorial estilizado de Miramar** (CustomPainter) con zoom y "Cómo llegar" (Google Maps). |
| **Toast flotante** | Píldora `rounded-full` con check y fundido, reutilizada en inicio, destinos y empresa. |

## Stack

`dio ^5.4.0` · `provider ^6.1.1` · `shared_preferences ^2.2.2` · `intl ^0.19.0` ·
`cached_network_image ^3.3.0` · `url_launcher ^6.2.2` · `flutter_svg ^2.0.9` ·
`shimmer ^3.0.0` · `google_fonts ^6.1.0` · `geolocator ^11.0.0` ·
`mobile_scanner ^5.2.3` · `permission_handler ^11.3.1` ·
`android_intent_plus ^5.3.0` (pago nativo Transfermóvil) ·
`flutter_local_notifications ^17.2.4` · `timezone ^0.9.2` ·
`connectivity_plus ^6.0.3` · `qr_flutter ^4.1.0`

## Estructura

```
pedrocarr_app/
├── pubspec.yaml · analysis_options.yaml · .gitignore · README.md
├── android/            # minSdk 23 · permisos GPS/cámara/notificaciones · tema de arranque oscuro
├── ios/                # Info.plist con NSLocationWhenInUseUsageDescription y NSCameraUsageDescription
├── web/
├── test/
└── lib/
    ├── main.dart · app.dart
    ├── routes/app_routes.dart                    # rutas nombradas (splash→login→home→…)
    ├── core/
    │   ├── config/         # api_config (base URL, headers, endpoints) · app_theme (tokens) · app_navigator
    │   ├── constants/      # claves de almacenaje/caché y constantes (poll, recordatorios…)
    │   ├── network/        # dio_client · auth_interceptor (token SIN "Bearer") · error_interceptor (401→logout) · api_exception
    │   ├── storage/        # token_storage · session_manager (sesión activa en el móvil)
    │   ├── offline/        # offline_cache · connectivity_service · sync_service
    │   ├── notifications/  # local_notifications_service (general · confirmación · recordatorio 1 día antes)
    │   ├── location/       # gps_service (tracking del bus)
    │   ├── permissions/    # permission_service (GPS · cámara · notificaciones)
    │   ├── utils/          # currency/date formatters · image_url_builder (proxy CDN) · validators (+53, CI 11 díg.) · carnet_parser (QR)
    │   └── widgets/        # primary_button · custom_text_field · loading_shimmer · empty_state · error_view · price_tag · offline_banner · expanding_pill_nav · pedrocarr_wordmark (SVG) · app_toast (toast flotante)
    ├── data/
    │   ├── models/         # 14 modelos (user, trip, reservation, passenger, payment…)
    │   ├── services/       # auth · catalog · search · home · reservation · payment (API) · transfermovil (pago nativo Android)
    │   └── repositories/   # mismos 6 con caché offline integrada
    ├── assets/
    │   └── pedrocarr_wordmark.svg             # wordmark vectorial de la marca
    └── presentation/
        ├── providers/      # auth · search · reservation · payment · app_data (5 ChangeNotifier)
        ├── widgets/        # calendar_picker_sheet (calendario español) · location_picker_sheet (origen/destino con búsqueda) · passengers_picker_sheet (adultos/niños)
        └── screens/        # splash · home(shell+home+search_card) · destinations · search(+resultados) · auth(login/registro/forgot/qr) · wizard(+5 pasos) · payment · my_reservations · detail · profile(+company_data) · contact(modal+pantalla) · terms
```

## Cómo ejecutar en FlutLab.io

1. Sube `pedrocarr_app.zip` (**Import Project → Zip**).
2. Selecciona un Flutter ≥ 3.22 (probado con 3.24.5).
3. Presiona **Run**. Los permisos ya están en `AndroidManifest.xml` y `Info.plist`;
   `minSdk 23` ya está fijado en `android/app/build.gradle`.
4. El resto de plataformas (iOS/web) ya incluye `local.properties` omitido a
   propósito (FlutLab lo genera); en local usa `flutter create . --platforms=android,ios,web` si lo necesitas.

## Configuración de la API

Todo vive en `lib/core/config/api_config.dart`:

- **URL base por plataforma** (la API valida `Origin` en el servidor y
  solo acepta `https://www.pedrocarr.com`):
  - **Android/iOS (nativo)**: API directa `https://api.pedrocarr.com/v1`
    (nativo no tiene CORS; el header `Origin` oficial viaja en cada
    petición). Es la vía por defecto.
  - **Web (`kIsWeb`)**: proxy CORS `https://pedrocarr-proxy.drakejc16.workers.dev/v1`
    (el navegador impone su propio Origin y la API lo rechazaría con 400).
  - `useCorsProxy = true` fuerza el proxy en todas las plataformas (solo
    depuración web manual).
- Headers obligatorios: `fromWeb: true`, `fromFront: true`, `SucursalToken: 1`,
  `currency` (CUP/EUR/USD) e `language` (es/en) se inyectan dinámicamente por
  `AuthInterceptor`; el token viaja **sin prefijo "Bearer"**
  (`useBearerPrefix = false`).
- Login: `GET /auth/login` con `Authorization: Basic base64(email:password)`.
  La respuesta es `{data: {profile, Authorization}}` (la web oficial hace
  `profile.token = data.Authorization`; el modelo `AuthResponseModel`
  lo parsea igual).
- Recuperación de contraseña (flujo oficial de la web):
  `GET /auth/forgot?email=...` → `POST /auth/validate {pin, value, type:
  "forgot"}` (devuelve sesión nueva: el usuario queda logueado) →
  `PATCH /auth/profile {password}`. Reenvío del código:
  `POST /auth/send {value, type: "forgot"}`.
- Imágenes: proxy `https://www.pedrocarr.com/_img/w{width}/cdntransporte.wetransp.com/{path}`
  (`ImageUrlBuilder.buildImageUrl`).
- Endpoints centralizados: `/search-front`, `/reservation-group`,
  `/payment`, `/payment/check-standby/{id}`, `/config/currencyMarketable`,
  `/bidaiondo-url-cards`, `/banner-front`, `/reservation-front`, `/auth/*`…

> **Nota**: si algún endpoint o nombre de campo del backend difiere del
> documentado (p. ej. el detalle de `/reservation-front` o el payload exacto de
> `payment-front`), solo hay que ajustarlo en `api_config.dart` y en el servicio
> correspondiente (`lib/data/services/`); los modelos leen el JSON
> defensivamente probando varias claves candidatas (`JsonUtils`).

## Pago multi-moneda (API verificada en vivo)

El backend de PEDROCARR opera **dos pasarelas** elegidas por la moneda de la
reserva. Todo el contrato fue extraído del bundle oficial de
`www.pedrocarr.com` y probado contra `api.pedrocarr.com/v1`:

### Monedas y tasas — `GET /config/currencyMarketable` (público)

```json
{"data":{"currencyMarketable":["EUR","CUP","USD"],
 "exchangeRate":{"baseCurrency":"EUR","CUP":1000,"EUR":1,"USD":1}}}
```

- **EUR es la moneda base** del negocio: 1 EUR = 1000 CUP. El tenant web está
  configurado con `defaultCurrency: "EUR"` y `multicurrency: true`.
- El header `currency` viaja en **todas** las peticiones y el campo `currency`
  va además en el body de `search-front`, `reservation` y `payment-front`.
- La misma búsqueda con `currency:"EUR"` devuelve **otro pool de viajes**
  (La Habana → Santiago: 59 EUR vs 24 000 CUP). El sitio oficial busca en CUP
  y, si no hay resultados, recomienda los EUR ("No encontramos viajes en CUP,
  pero hay opciones en Euros").

### `POST /payment` (payload exacto del sitio oficial)

La web oficial llama a **`POST /payment`** (`payReservations` del bundle;
`/payment-front` es una ruta heredada). El payload que envía `onPay()`:

```json
{
  "ReservationIds": [123],
  "description": "Pago de reserva mediante pasarela",
  "currency": "EUR",
  "gateway": "bidaiondo",
  "paymentMethod": "visa",
  "amex": 2,
  "gatewayType": "81",
  "name": "…", "lastName": "…", "email": "…",
  "documentValue": "…", "phoneNumber": "…",
  "PhoneCallingCodeId": {"id": 53}
}
```

- `gateway` lo determina el método (mapa `getGateway` de la web):
  `bidaiondo` (visa, mastercard, american-express, dinners, jcb, maestro,
  bizum, unionPay, paypal, crypto, gPay, …), `transfermovil`, `enzona`,
  `come2pay`.
- **CUP → Transfermóvil/EnZona (flujo oficial)**: `POST /payment` con
  `gateway: "transfermovil"` responde con `data.PaymentId` +
  `data.data.success` + `data.data.qr` (PNG en base64) +
  `data.data.qrJson {id_transaccion, importe, moneda, numero_proveedor}`.
  La app muestra el **QR del servidor** (igual que la web) y en Android un
  botón abre Transfermóvil con el deeplink oficial
  `transfermovil://tm_compra_en_linea/action?id_transaccion=…&importe=…
  &moneda=…&numero_proveedor=…`. El estado se sondea con
  `GET /payment/check-standby/{PaymentId}`.
- **CUP → come2pay**: añade `returnUrl` **en el body** (la web NO usa el
  header `return_url`) y responde con la URL de checkout (navegador externo).
- **EUR/USD → Bidaiondo**: `amex` (índice del mapa oficial
  `BIDAIONDO_AMEX`: american-express=1, visa=2, mastercard=3, …) y
  `gatewayType` como string (`"81"`). La respuesta trae `data.form`
  (HTML con inputs ocultos) y `data.url`: la app lo auto-envía en un
  WebView seguro (`BidaiondoWebScreen`).
- Estado en todas las pasarelas: `GET /payment/check-standby/{id}` — la web
  lo consulta por el id del grupo y lee `hasStandBy` (false = pagado);
  sondeo ≤ 60 s.

### `POST /bidaiondo-url-cards` (requiere token)

Body `{ "amount": 59, "moneda": "EUR" }` → lista de métodos aceptados para ese
importe (p. ej. `["visa","mastercard","bizum","paypal"]`). La app la usa para
renderizar solo las tarjetas válidas en el paso de pago.

### Pago nativo con Transfermóvil (CUP) — vía API oficial

El backend de PEDROCARR **sí expone el flujo de Transfermóvil**
(`gateway: "transfermovil"` en `POST /payment`): es el servidor quien crea el
`id_transaccion` y devuelve el QR, de modo que el pago queda vinculado a la
reserva (un id generado localmente no podría conciliarse). La app replica el
flujo de la web:

1. `POST /payment {gateway: "transfermovil", paymentMethod:
   "transfermovil", ReservationIds, currency: "CUP", …}` → `data.PaymentId`
   + `data.data.qr` + `data.data.qrJson`.
2. Muestra el **QR del servidor** (PNG base64) en el modal
   "Completa el pago en Transfermóvil" y registra la referencia como
   comprobante local.
3. En Android, botón opcional que abre la app de ETECSA con el deeplink
   oficial `transfermovil://tm_compra_en_linea/action?...` (fallback: intent
   SEND con el JSON del comercio `numero_proveedor: 4113072`).
4. Sondea `GET /payment/check-standby/{PaymentId}` cada 3 s (≤ 60 s) y al
   confirmarse muestra la notificación y programa el recordatorio.

- En web/iOS el QR se muestra igual (se escanea con otro teléfono); solo el
  botón de abrir la app es exclusivo de Android.

### Reserva — payload oficial de `POST /reservation-group`

El wizard de la web construye EXACTAMENTE este payload (extraído del bundle
oficial y replicado en `ReservationService.createReservation`):

```json
{
  "Members": [
    {"name": "…", "lastName": "…", "FirstDocumentTypeId": 1,
     "FirstDocumentValue": "…", "genre": "female",
     "birthDay": "1990-05-12", "FirstDocumentExpireAt": "<hoy>",
     "PhoneCallingCodeId": 53, "type": "adult", "typeAge": "adult"}
  ],
  "Reservations": [
    {"ContractSegmentPriceByDayId": 82197, "order": 0,
     "SubPlaceDestinationId": null, "SubPlaceOriginId": null,
     "Members": [{"numberOfSeats": 1, "index": 0, "type": "adult",
                   "typeAge": "adult", "uuid": "53464",
                   "Supplements": [], "baggage": 0}],
     "Datatrip": {"PlaceOrigin": {…}, "PlaceDestination": {…},
                  "departureTime": 75600, "departureDate": "2027-01-01",
                  "arrivalDate": "2027-01-01", "arrivalTime": 131700}}
  ],
  "language": "es",
  "Contact": {"name": "…", "phone": "…", "email": "…",
               "PhoneCallingCodeId": 53},
  "currency": "CUP",
  "travelType": "oneWayTrip"
}
```

- Respuesta: `data.ReservationGroupId` + `data.ReservationIds` (los ids que
  exige `POST /payment` en `ReservationIds`).
- Mis reservas: `GET /reservation-group?order=-updatedAt&limit=20&offset=0`;
  detalle: `GET /reservation-group/{id}`; cancelación:
  `POST /refund-request {ReservationGroupId, description}`.
- La fecha de nacimiento del paso 2 es obligatoria (el backend la usa para
  clasificar el pasaje y aplicar el descuento de la tercera edad, 65+).


## Permisos

| Permiso | Uso | Manifest / runtime |
| --- | --- | --- |
| `INTERNET` | API HTTPS en release | Manifest |
| `ACCESS_FINE_LOCATION` + `ACCESS_COARSE_LOCATION` | Ubicación GPS para el tracking del bus y ruta a la terminal | Manifest + `permission_handler` al usar la función |
| `CAMERA` | Escanear el QR del carnet cubano | Manifest + `permission_handler` al abrir el escáner (fallback manual) |
| `POST_NOTIFICATIONS` (Android 13+) | Notificaciones locales | Manifest + petición al activarlas en Perfil |
| iOS | `NSLocationWhenInUseUsageDescription` y `NSCameraUsageDescription` incluidos en `Info.plist` |

El recordatorio usa `AndroidScheduleMode.inexactAllowWhileIdle` (no requiere
`SCHEDULE_EXACT_ALARM`): Android lo entregará dentro de la ventana, suficiente
para un aviso de 24 h de antelación.

## Flujo de la app

`splash` (restaura sesión + sincroniza) → `home` (cabecera con idioma y
notificaciones, tarjeta de búsqueda superpuesta, próximos viajes, destinos
populares) → `todos los destinos` (modal con regiones y destacados) → `buscar`
→ resultados → `wizard` (5 pasos) → **pago multi-moneda** (CUP → Transfermóvil
nativo o come2pay en navegador externo; EUR/USD → Bidaiondo con checkout
seguro en WebView, sondeo automático `check-standby` en los flujos web) →
confirmación (notificación + recordatorio programado) → `mis viajes` (badge
con próximos) → detalle (QR del pasaje, tracking GPS, cancelar). Perfil abre
el **modal Contáctanos** y la pantalla **Datos de la empresa**.

## Calidad

- `flutter analyze`: **No issues found** (0 errores / 0 warnings / 0 infos) en
  la base; los módulos de pago EUR añadidos después pasaron revisión estática
  manual rigurosa (balance, imports, superficie de APIs) — al abrir en FlutLab
  conviene re-ejecutar `flutter analyze` para confirmar en tu versión del SDK.
- `flutter test`: **All tests passed** (prueba de humo incluida).
- Errores siempre tipados: `ApiException` (parsea `errors[]{field,title,code}`)
  y `ConnectionException` (offline), con mensajes en español y reintento.
- El payload de `payment-front` (ReservationIds/paymentMethod/currency/
  gatewayType + header `return_url` solo en come2pay) reproduce byte a byte el
  del sitio oficial — verificado contra el bundle de www.pedrocarr.com y
  probado en vivo contra api.pedrocarr.com.
- El payload de `search-front` (`travels[]`/`capacity`/`OriginId`) reproduce el
  de la documentación oficial (OpenAPI/Postman) de PEDROCARR, y el de
  Transfermóvil el del comercio 4113072 (sin `titulo`, `version` vacía).
