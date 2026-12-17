# PEDROCARR — App de reservas de pasajes interprovinciales (Cuba)

Aplicación Flutter para **buscar, reservar y pagar** pasajes de ómnibus
interprovinciales en Cuba, consumiendo la API de PEDROCARR
(`https://api.pedrocarr.com/v1`).

> **Estado:** en desarrollo. El flujo principal (búsqueda → reserva → pago)
> funciona contra la API real. Hay features parciales, código huérfano y
> bugs conocidos listados más abajo. Este README describe el **estado real
> del código**, no aspiraciones ni planes.

---

## Tabla de contenidos

- [Stack](#stack)
- [Estructura del código](#estructura-del-código)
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
| mobile_scanner | ^5.2.3 | Escaneo de QR (no cableado al flujo) |
| permission_handler | ^11.3.1 | Permisos en runtime |
| android_intent_plus | ^5.3.0 | Apertura nativa de Transfermóvil (Android) |
| cached_network_image | ^3.3.0 | Caché de imágenes remotas |
| url_launcher | ^6.2.2 | Checkout externo (come2pay) y Google Maps |
| webview_flutter | ^4.8.0 | Checkout Bidaiondo (EUR/USD) |
| flutter_svg | ^2.0.9 | Wordmark vectorial de la marca |
| shimmer | ^3.0.0 | Placeholder de carga |
| google_fonts | ^6.1.0 | Tipografía Plus Jakarta Sans |
| intl | ^0.19.0 | Formato de moneda y fecha |
| qr_flutter | ^4.1.0 | QR del pasaje en detalle de reserva |

dev_dependencies: `flutter_test` (sdk), `flutter_lints ^4.0.0`.

---

## Estructura del código

`lib/` contiene **117 archivos Dart**:
lib/
├── main.dart · app.dart
├── routes/ # 15 rutas nombradas
├── core/
│ ├── config/ # API config, tema, navegador
│ ├── constants/ # claves de almacenamiento, poll, recordatorios
│ ├── network/ # Dio client + interceptores + ApiException
│ ├── storage/ # TokenStorage, SessionManager
│ ├── offline/ # OfflineCache, ConnectivityService, SyncService
│ ├── notifications/ # LocalNotificationsService
│ ├── location/ # GPS + Haversine
│ ├── permissions/ # PermissionService
│ ├── utils/ # validators, formatters, carnet parser
│ └── widgets/ # 11 widgets reutilizables
├── data/
│ ├── models/ # 18 modelos (user, trip, reservation, payment…)
│ ├── services/ # 8 servicios (auth, catalog, home, payment…)
│ ├── repositories/ # 6 repositorios con caché offline
│ └── tracking/ # catálogo vial estático de Cuba
└── presentation/
├── providers/ # 6 ChangeNotifier (5 registrados + TrackingProvider)
├── widgets/ # pickers reutilizables (calendario, ubicación, pasajeros, QR)
└── screens/ # 37 pantallas (auth, home, búsqueda, wizard, reservas, pago, perfil…)


**Este repo contiene:** `lib/`, `pubspec.yaml`, `README.md`.
**No contiene:** `android/`, `ios/`, `web/`, `test/`, `assets/`,
`analysis_options.yaml`. Ver [Notas sobre el repositorio](#notas-sobre-el-repositorio).

---

## Cómo ejecutar

1. Requiere Flutter SDK con Dart `>=3.0.0 <4.0.0`.
2. Regenerar las carpetas de plataforma ausentes:
   ```bash
   flutter create . --platforms=android,ios