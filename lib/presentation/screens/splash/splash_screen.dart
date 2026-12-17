import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/pedrocarr_wordmark.dart';
import '../../../routes/app_routes.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/reservation_provider.dart';

/// Splash de PEDROCARR — paridad con `splash.html`.
///
/// Escena animada en contorno blanco sobre azul corporativo (`#00237D`):
/// - **Ómnibus Yutong** entra por la izquierda, recorre Cuba y sale por
///   la derecha (0–90 %), con ruedas girando y micro-suspensión del chasis.
/// - **Paisaje paralaje**: nubes (14 s), mogotes (9 s), palmas (3,8 s)
///   y carretera (1,05 s) — cada capa a su velocidad.
/// - **Barra de progreso** + estado + porcentaje abajo.
/// - **Logo PEDROCARR** aparece **centrado en toda la pantalla** al 90–100 %
///   mientras la escena se desvanece (84–92 %).
///
/// El splash dura ~5 s; en paralelo se restaura la sesión y se arranca
/// la sincronización (igual que la versión anterior).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  // ── Paleta del splash ──────────────────────────────────────────────
  static const Color _bg = Color(0xFF00237D); // azul corporativo PEDROCARR
  static const Color _white = Colors.white;

  // ── Timing ─────────────────────────────────────────────────────────
  // 22 %/s → 100 % en ~4,545 s. Usamos 4500 ms (≈45 ms de diferencia).
  static const Duration _sceneDuration = Duration(milliseconds: 4500);
  // Fade-out del footer inferior (500 ms) — se espera antes de navegar
  // para que la transición se vea igual que en el HTML.
  static const Duration _footerFadeDuration = Duration(milliseconds: 500);

  /// Timeout defensivo para `restoreSession()`.
  ///
  /// Con el fix en `AuthProvider` (el refresh de perfil es fire-and-forget)
  /// `restoreSession()` completa en milisegundos, así que este timeout
  /// nunca debería dispararse. Es una red de seguridad por si en el futuro
  /// alguien vuelve a añadir un `await` bloqueante dentro.
  static const Duration _restoreTimeout = Duration(seconds: 5);

  late final AnimationController _sceneController;

  // ── SVG inline (cero assets, cero red) ─────────────────────────────

  /// Nubes: patrón repetido cada 390 px (2 copias → viewBox 780).
  static const String _cloudsSvg = '''
<svg viewBox="0 0 780 240" fill="none" xmlns="http://www.w3.org/2000/svg">
  <g stroke="#ffffff" stroke-opacity="0.45" stroke-width="1.3" stroke-linecap="round">
    <g>
      <path d="M 35 44 L 82 44 M 46 44 A 10 10 0 0 1 64 38 A 7 7 0 0 1 76 44"/>
      <path d="M 235 30 L 295 30 M 248 30 A 12 12 0 0 1 272 22 A 9 9 0 0 1 288 30"/>
    </g>
    <g transform="translate(390, 0)">
      <path d="M 35 44 L 82 44 M 46 44 A 10 10 0 0 1 64 38 A 7 7 0 0 1 76 44"/>
      <path d="M 235 30 L 295 30 M 248 30 A 12 12 0 0 1 272 22 A 9 9 0 0 1 288 30"/>
    </g>
  </g>
</svg>''';

  /// Mogotes / montañas cubanas (2 copias → viewBox 780).
  static const String _mountainsSvg = '''
<svg viewBox="0 0 780 240" fill="none" xmlns="http://www.w3.org/2000/svg">
  <g stroke="#ffffff" stroke-opacity="0.35" stroke-width="1.4" stroke-linecap="round">
    <path d="M 0 186 Q 45 148 92 165 Q 135 180 175 144 Q 220 110 272 152 Q 325 185 390 186"/>
    <path d="M 390 186 Q 435 148 482 165 Q 525 180 565 144 Q 610 110 662 152 Q 715 185 780 186"/>
  </g>
</svg>''';

  /// Palmas reales en plano medio (2 copias → viewBox 780).
  static const String _palmsSvg = '''
<svg viewBox="0 0 780 240" fill="none" xmlns="http://www.w3.org/2000/svg">
  <defs>
    <g id="palm" stroke="#ffffff" stroke-width="1.35" stroke-linecap="round" stroke-linejoin="round" fill="none">
      <path d="M 0 0 Q -1.5 -24 0 -48"/>
      <path d="M -2 -36 L 2 -36 M -1.5 -42 L 1.5 -42" stroke-opacity="0.6" stroke-width="1"/>
      <path d="M 0 -48 Q -12 -56 -20 -46"/>
      <path d="M 0 -48 Q -10 -62 -17 -57"/>
      <path d="M 0 -48 Q 0 -65 3 -60"/>
      <path d="M 0 -48 Q 11 -62 18 -55"/>
      <path d="M 0 -48 Q 13 -54 20 -45"/>
      <path d="M 0 -48 Q -8 -48 -12 -39"/>
      <path d="M 0 -48 Q 8 -48 12 -39"/>
    </g>
  </defs>
  <g>
    <use href="#palm" x="65" y="186" transform="scale(0.85)" opacity="0.75"/>
    <use href="#palm" x="195" y="186" opacity="0.85"/>
    <use href="#palm" x="325" y="186" transform="scale(0.8)" opacity="0.7"/>
  </g>
  <g transform="translate(390, 0)">
    <use href="#palm" x="65" y="186" transform="scale(0.85)" opacity="0.75"/>
    <use href="#palm" x="195" y="186" opacity="0.85"/>
    <use href="#palm" x="325" y="186" transform="scale(0.8)" opacity="0.7"/>
  </g>
</svg>''';

  /// Línea superior de la carretera (estática).
  static const String _roadMainSvg = '''
<svg viewBox="0 0 390 240" fill="none" xmlns="http://www.w3.org/2000/svg">
  <line x1="0" y1="186" x2="390" y2="186" stroke="#ffffff" stroke-width="1.8"/>
</svg>''';

  /// Guiones de la carretera (2 copias → viewBox 780, animados).
  static const String _roadDashesSvg = '''
<svg viewBox="0 0 780 240" fill="none" xmlns="http://www.w3.org/2000/svg">
  <g stroke="#ffffff" stroke-opacity="0.7" stroke-width="1.6" stroke-linecap="round">
    <line x1="15" y1="196" x2="55" y2="196"/>
    <line x1="105" y1="196" x2="155" y2="196"/>
    <line x1="205" y1="196" x2="245" y2="196"/>
    <line x1="295" y1="196" x2="345" y2="196"/>
    <line x1="405" y1="196" x2="445" y2="196"/>
    <line x1="495" y1="196" x2="545" y2="196"/>
    <line x1="595" y1="196" x2="635" y2="196"/>
    <line x1="685" y1="196" x2="735" y2="196"/>
  </g>
</svg>''';

  /// Ómnibus Yutong PEDROCARR — paridad exacta con `splash.html`.
  ///
  /// viewBox 305×100 (incluye el espejo retrovisor que llega a x≈302).
  /// Las ruedas NO van aquí: se posicionan aparte para que solo el chasis
  /// haga el rebote (como en el HTML, donde `anim-chassis` no incluye las ruedas).
  static const String _busBodySvg = '''
<svg viewBox="0 0 305 100" fill="none" xmlns="http://www.w3.org/2000/svg">
  <defs>
    <g id="pedrocarrBusLogo">
      <path d="M208.759 214.569V191.604L261.272 226.006L208.726 260.443V239.137C188.183 238.532 91.9495 240.606 90.8281 335.18V424.494H172.305V340.394H198.925C214.359 340.581 229.71 338.112 244.306 333.094C257.524 328.497 269.549 321.008 279.505 311.172C289.635 300.949 297.405 288.633 302.268 275.087C307.65 260.779 310.341 244.333 310.341 225.748V224.862C310.341 206.57 307.65 190.497 302.268 176.645C296.885 162.793 289.41 151.276 279.841 142.096C269.995 132.79 258.218 125.768 245.349 121.531C231.893 116.934 217.005 114.642 200.686 114.657H90.8281V118.526C91.8598 213.156 188.16 215.23 208.737 214.602" fill="#00237d"/>
      <path d="M540.968 196.661V120.073H346.965V424.494H541.999V347.526H426.479V306.686H532.053V234.753H426.479V196.661H540.968Z" fill="#00237d"/>
      <path d="M804.898 158.95C777.088 132.901 739.086 120.062 690.745 120.062H603.012V424.494H690.084C737.034 424.494 775.081 410.881 803.518 383.688C832.322 356.462 846.72 318.744 846.712 270.534C846.712 221.935 832.662 184.606 804.898 158.95ZM692.136 343.242H683.905V200.54H692.136C736.989 200.54 764.462 224.256 764.462 272.866C764.462 319.963 736.339 343.242 692.136 343.242Z" fill="#00237d"/>
      <path d="M1121.63 219.984C1121.63 186.938 1111.68 162.067 1091.45 145.337C1071.22 128.606 1044.85 120.062 1011.93 120.062H902.934V424.494H984.163V323.035H992.742L1042.84 424.494H1130.92L1071.92 307.471C1105.17 291.537 1121.63 262.371 1121.63 220.006M1009.49 251.112H984.163V194.709H1009.88C1031.18 194.709 1041.77 204.05 1041.77 223.101C1041.77 239.809 1031.15 251.135 1009.54 251.135" fill="#00237d"/>
      <path d="M1309.49 114.612C1270.06 114.612 1236.12 129.784 1208.35 160.509C1180.59 190.785 1166.54 228.148 1166.54 272.093C1166.54 316.038 1180.25 353.345 1207.68 383.689C1235.45 413.965 1269.03 429.17 1308.78 429.17C1348.53 429.17 1382.15 413.999 1409.57 383.285C1437.33 352.583 1451.06 315.231 1451.06 270.927C1451.06 226.993 1437.34 189.675 1409.93 159.724C1382.83 129.784 1349.25 114.612 1309.5 114.612M1351.65 323.798C1340.32 338.589 1325.94 345.956 1309.14 345.956C1292.34 345.956 1277.97 338.589 1266.3 323.798C1254.97 309.019 1249.17 291.548 1249.17 271.689C1249.17 251.831 1254.99 234.371 1266.32 219.985C1277.98 205.205 1292.36 197.838 1309.15 197.838C1325.94 197.838 1340 205.205 1351.31 219.985C1362.98 234.371 1368.79 251.864 1368.79 271.689C1368.79 291.515 1362.98 309.019 1351.66 323.798" fill="#00237d"/>
      <path d="M1632.67 345.182C1615.85 345.182 1601.82 338.174 1590.85 323.798C1579.89 309.422 1574.39 292.311 1574.39 271.689C1574.39 251.068 1579.88 233.979 1590.85 219.603C1602.16 205.228 1615.87 198.219 1632.67 198.219C1656.66 198.219 1674.16 212.214 1684.77 240.202L1755.72 202.077C1747.6 177.735 1732.6 156.27 1712.53 140.28C1691.96 123.157 1665.58 114.59 1633.71 114.59C1592.91 114.59 1558.98 129.762 1531.9 160.486C1504.82 191.211 1491.47 228.125 1491.47 272.071C1491.47 317.563 1504.82 355.263 1531.57 384.821C1558.63 414.369 1591.87 429.148 1632 429.148C1663.86 429.148 1690.61 420.581 1711.86 403.873C1733.43 386.761 1748.19 365.747 1756.71 340.887L1685.42 302.392C1675.28 330.795 1657.75 345.182 1632.67 345.182Z" fill="#00237d"/>
      <path d="M1874.38 120.062L1772.58 424.494H1857.58L1870.95 380.952H1963.84L1977.9 424.494H2063.94L1962.13 120.062H1874.38ZM1891.2 309.803L1917.93 221.935L1944.68 309.803H1891.2Z" fill="#00237d"/>
      <path d="M2322.74 219.984C2322.74 186.938 2312.8 162.067 2292.57 145.337C2272.34 128.606 2245.96 120.062 2213.04 120.062H2104.05V424.494H2185.28V323.035H2193.85L2243.9 424.494H2331.98L2273.03 307.471C2306.28 291.537 2322.74 262.371 2322.74 220.006M2210.61 251.112H2185.23V194.709H2210.94C2232.25 194.709 2242.84 204.05 2242.84 223.101C2242.84 239.809 2232.22 251.135 2210.61 251.135" fill="#00237d"/>
      <path d="M2553.77 307.471C2587.01 291.537 2603.47 262.371 2603.47 220.007C2603.47 186.961 2593.52 162.089 2573.29 145.359C2553.06 128.629 2526.7 120.084 2493.78 120.084H2384.77V424.494H2466.01V323.035H2474.58L2524.63 424.494H2612.72L2553.77 307.471ZM2491.39 251.09H2466.01V194.709H2491.73C2513.03 194.709 2523.61 204.05 2523.61 223.101C2523.61 239.809 2512.99 251.135 2491.39 251.135" fill="#00237d"/>
    </g>
    <clipPath id="yutongBodyClip">
      <path d="M 8 15
               C 9 11, 12 10, 17 10
               L 252 10
               C 266 10, 275 17, 280 31
               L 287 61
               C 289 70, 288 76, 284 79
               L 246 79
               C 245 63, 220 63, 219 79
               L 92 79
               C 91 63, 66 63, 65 79
               L 16 79
               C 9 79, 6 77, 6 71
               L 5 46
               C 5 32, 6 21, 8 15 Z"/>
    </clipPath>
  </defs>

  <!-- Aire acondicionado en el techo -->
  <path d="M 122 10 L 130 5 L 222 5 L 229 10 Z" fill="#ffffff" stroke="#ffffff" stroke-width="1.3" stroke-linejoin="round"/>

  <!-- Base blanca de la carrocería Yutong -->
  <path d="M 8 15
           C 9 11, 12 10, 17 10
           L 252 10
           C 266 10, 275 17, 280 31
           L 287 61
           C 289 70, 288 76, 284 79
           L 246 79
           C 245 63, 220 63, 219 79
           L 92 79
           C 91 63, 66 63, 65 79
           L 16 79
           C 9 79, 6 77, 6 71
           L 5 46
           C 5 32, 6 21, 8 15 Z" fill="#ffffff"/>

  <!-- Elementos internos recortados por la silueta exacta de la carrocería -->
  <g clip-path="url(#yutongBodyClip)">
    <!-- 1. LIBREA AZUL REAL PEDROCARR (bloque trasero + cuña + flecha) -->
    <path d="M 0 32
             L 42 32
             C 66 41, 96 47, 136 49
             L 135 41.5
             L 155 53.5
             L 134 65.5
             L 135 58
             C 102 56.5, 82 59, 65 79
             L 0 79 Z" fill="#00237d"/>

    <!-- Cuña blanca afilada desde el borde trasero -->
    <path d="M 0 43
             C 19 41, 38 43, 57 48.5
             C 36 46, 17 46, 0 51 Z" fill="#ffffff"/>

    <!-- Detalle azul en el extremo delantero inferior -->
    <path d="M 255 68 C 268 66, 280 61, 288 55 L 288 61 C 279 67, 267 71, 253 72 Z" fill="#00237d"/>

    <!-- 2. FRANJA PANORÁMICA DE VENTANAS EN AZUL OSCURO -->
    <path d="M 0 10
             L 254 10
             C 268 10, 277 17, 282 31
             L 289 62
             L 264 59
             C 256 57, 251 48, 245 40
             C 238 32, 228 31, 212 31
             L 0 31 Z" fill="#00237d"/>

    <!-- Detalle azul superior en la cola del techo -->
    <path d="M 18 10 L 34 10 L 31 13 L 16 13 Z" fill="#00237d"/>

    <!-- Moldura blanca de cintura -->
    <path d="M 0 31 L 212 31 C 228 31, 238 32, 245 40 C 251 48, 256 57, 264 59 L 289 62" stroke="#ffffff" stroke-width="1.3" stroke-linecap="round" fill="none"/>

    <!-- Divisiones de ventanas laterales -->
    <g stroke="#ffffff" stroke-width="0.9" stroke-opacity="0.65">
      <line x1="42" y1="10" x2="42" y2="31"/>
      <line x1="84" y1="10" x2="84" y2="31"/>
      <line x1="126" y1="10" x2="126" y2="31"/>
      <line x1="168" y1="10" x2="168" y2="31"/>
      <line x1="210" y1="10" x2="210" y2="31"/>
    </g>

    <!-- 3. LOGOTIPO OFICIAL PEDROCARR sobre la librea -->
    <use href="#pedrocarrBusLogo" transform="translate(154, 32.5) scale(0.031)"/>

    <!-- Líneas sutiles de compuertas de equipaje -->
    <g stroke="#00237d" stroke-width="0.75" stroke-opacity="0.4">
      <line x1="108" y1="62" x2="108" y2="79"/>
      <line x1="154" y1="64" x2="154" y2="79"/>
      <line x1="202" y1="62" x2="202" y2="79"/>
    </g>
  </g>

  <!-- Contorno exterior blanco nítido de la carrocería -->
  <path d="M 8 15
           C 9 11, 12 10, 17 10
           L 252 10
           C 266 10, 275 17, 280 31
           L 287 61
           C 289 70, 288 76, 284 79
           L 246 79
           C 245 63, 220 63, 219 79
           L 92 79
           C 91 63, 66 63, 65 79
           L 16 79
           C 9 79, 6 77, 6 71
           L 5 46
           C 5 32, 6 21, 8 15 Z" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linejoin="round"/>

  <!-- Parabrisas frontal / puerta delantera -->
  <path d="M 263 32 L 276 32 L 281 55 L 263 52 Z" fill="#00237d" stroke="#ffffff" stroke-width="1.1"/>

  <!-- Espejo retrovisor delantero ("oreja de conejo") -->
  <path d="M 272 25 L 295 25 C 299 25, 301 27, 301 31 L 302 41 C 302 43.5, 299 43.5, 298 41 L 297 31 C 297 29, 295.5 28.5, 293 28.5 L 272 28.5 Z" fill="#ffffff" stroke="#ffffff" stroke-width="1.2"/>
</svg>''';

  /// Rueda en contorno blanco con 8 radios giratorios (paridad con HTML).
  static const String _wheelSvg = '''
<svg viewBox="-15 -15 30 30" fill="none" xmlns="http://www.w3.org/2000/svg">
  <circle cx="0" cy="0" r="14.5" fill="#00237d" stroke="#ffffff" stroke-width="1.9"/>
  <circle cx="0" cy="0" r="10.8" fill="none" stroke="#ffffff" stroke-width="0.8" stroke-opacity="0.6"/>
  <g stroke="#ffffff" stroke-width="1.15">
    <circle cx="0" cy="0" r="7.8" fill="none"/>
    <line x1="0" y1="-7.8" x2="0" y2="7.8"/>
    <line x1="-7.8" y1="0" x2="7.8" y2="0"/>
    <line x1="-5.5" y1="-5.5" x2="5.5" y2="5.5"/>
    <line x1="-5.5" y1="5.5" x2="5.5" y2="-5.5"/>
    <circle cx="0" cy="0" r="2.6" fill="#00237d"/>
  </g>
</svg>''';

  // ── Ciclo de vida ──────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _sceneController = AnimationController(
      vsync: this,
      duration: _sceneDuration,
    );
    _sceneController.forward();
    _run();
  }

  @override
  void dispose() {
    _sceneController.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final appData = context.read<AppDataProvider>();
    final auth = context.read<AuthProvider>();
    final reservations = context.read<ReservationProvider>();

    // Bootstrap de red/catálogos en paralelo con la animación.
    // `catchError` evita "unhandled future error" en consola si el
    // backend falla (FlutLab web, sin conexión, etc.).
    unawaited(
      appData
          .bootstrap(reservationProvider: reservations)
          .catchError((Object e) {
        debugPrint('⚠️ bootstrap error: $e');
      }),
    );

    // Espera a la restauración de sesión Y a que termine la animación
    // + el fade-out del footer (500 ms), igual que en el HTML.
    //
    // Defensivo:
    // - `timeout(5 s)` en `restoreSession()`: con el fix del AuthProvider
    //   (refresh de perfil fire-and-forget) ya NO bloquea en red, así
    //   que este timeout nunca debería dispararse. Es una red de
    //   seguridad por si alguien vuelve a añadir un `await` bloqueante.
    // - `try/catch` alrededor del `Future.wait`: si cualquier Future
    //   lanza (excepción no capturada en un provider), el splash
    //   navega igualmente con el estado actual de `auth.isLoggedIn`.
    try {
      await Future.wait([
        auth.restoreSession().timeout(
          _restoreTimeout,
          onTimeout: () {
            debugPrint('⚠️ restoreSession timeout (5 s) — navegando igual');
          },
        ),
        Future<void>.delayed(_sceneDuration + _footerFadeDuration),
      ]);
    } catch (e, st) {
      debugPrint('❌ splash _run error: $e\n$st');
      // No relanzamos: navegamos con el estado actual.
    }

    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(
      auth.isLoggedIn ? Routes.home : Routes.login,
    );
  }

  // ── Curvas ─────────────────────────────────────────────────────────

  static double _easeOutCubic(double t) {
    final u = 1 - t;
    return 1 - u * u * u;
  }

  static double _easeInCubic(double t) => t * t * t;

  static double _clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

  // ── Build ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: AnimatedBuilder(
        animation: _sceneController,
        builder: (context, _) {
          final pct = _sceneController.value * 100.0;
          final elapsedMs =
              _sceneController.value * _sceneDuration.inMilliseconds;

          // ── Paralaje (px virtuales) — velocidades del HTML ──
          final cloudOffset = (elapsedMs / 14000) * 390;
          final mountainOffset = (elapsedMs / 9000) * 390;
          final palmOffset = (elapsedMs / 3800) * 390;
          final roadOffset = (elapsedMs / 1050) * 390;

          // ── Posición del bus — valores exactos del HTML ──
          // -305 → 40 (entrada) → 68 (crucero) → 420 (salida)
          double busX;
          if (pct < 24) {
            busX = -305 + 345 * _easeOutCubic(pct / 24);
          } else if (pct < 74) {
            busX = 40 + 28 * ((pct - 24) / 50);
          } else {
            busX = 68 + 352 * _easeInCubic(_clamp01((pct - 74) / 16));
          }

          // ── Ruedas: 0,5 s / vuelta ──
          final wheelAngle = (elapsedMs / 500) * 2 * math.pi;

          // ── Micro-suspensión neumática del chasis (ciclo 1,15 s) ──
          // 0–30 % → 0; 30–65 % → -1.3; 65–100 % → 0.6
          final bouncePhase = (elapsedMs % 1150) / 1150;
          double bounceY;
          if (bouncePhase < 0.30) {
            bounceY = -1.3 * (bouncePhase / 0.30);
          } else if (bouncePhase < 0.65) {
            bounceY = -1.3 + 1.9 * ((bouncePhase - 0.30) / 0.35);
          } else {
            bounceY = 0.6 * (1 - (bouncePhase - 0.65) / 0.35);
          }

          // ── Escena: fade-out 84–92 % ──
          double sceneOpacity = 1.0;
          double sceneScale = 1.0;
          if (pct >= 84) {
            final fade = _clamp01((pct - 84) / 8);
            sceneOpacity = 1 - fade;
            sceneScale = 1 - 0.04 * fade;
          }

          // ── Logo final: fade-in 90–100 % ──
          double logoOpacity = 0.0;
          double logoScale = 0.92;
          if (pct >= 90) {
            final t = _easeOutCubic(_clamp01((pct - 90) / 10));
            logoOpacity = t;
            logoScale = 0.92 + 0.08 * t;
          }

          return Stack(
            children: [
              // ── Capa 1: contenido (escena + footer) ──
              // El logo NO vive aquí: se dibuja en la capa 2, centrado en
              // TODA la pantalla (independiente del footer inferior).
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 48,
                  ),
                  child: Column(
                    children: [
                      const SizedBox(height: 16),
                      Expanded(
                        child: sceneOpacity > 0
                            ? Center(
                                child: Opacity(
                                  opacity: sceneOpacity,
                                  child: Transform.scale(
                                    scale: sceneScale,
                                    child: _buildScene(
                                      cloudOffset: cloudOffset,
                                      mountainOffset: mountainOffset,
                                      palmOffset: palmOffset,
                                      roadOffset: roadOffset,
                                      busX: busX,
                                      bounceY: bounceY,
                                      wheelAngle: wheelAngle,
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      _buildBottomLoading(pct),
                    ],
                  ),
                ),
              ),
              // ── Capa 2: logo PEDROCARR centrado en TODA la pantalla ──
              // `Positioned.fill` + `Center` → centro geométrico del
              // viewport (sin SafeArea, sin padding, sin verse desplazado
              // por el footer de progreso). `IgnorePointer` para que no
              // intercepte taps si se mostrara alguna interacción futura.
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Opacity(
                      opacity: logoOpacity,
                      child: Transform.scale(
                        scale: logoScale,
                        child: _buildFinalLogo(),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ── Escena ─────────────────────────────────────────────────────────

  Widget _buildScene({
    required double cloudOffset,
    required double mountainOffset,
    required double palmOffset,
    required double roadOffset,
    required double busX,
    required double bounceY,
    required double wheelAngle,
  }) {
    return AspectRatio(
      aspectRatio: 390 / 240,
      child: ShaderMask(
        // Máscara de borde: transparente en 0–8 % y 92–100 %, opaca en medio.
        shaderCallback: (bounds) => const LinearGradient(
          colors: [
            Color(0x00FFFFFF),
            Color(0xFFFFFFFF),
            Color(0xFFFFFFFF),
            Color(0x00FFFFFF),
          ],
          stops: [0.0, 0.08, 0.92, 1.0],
        ).createShader(bounds),
        blendMode: BlendMode.dstIn,
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: 390,
            height: 240,
            child: ClipRect(
              child: Stack(
                children: [
                  // Nubes (paralaje 14 s).
                  Positioned(
                    left: -(cloudOffset % 390),
                    top: 0,
                    width: 780,
                    height: 240,
                    child: SvgPicture.string(_cloudsSvg, fit: BoxFit.fill),
                  ),
                  // Mogotes (paralaje 9 s).
                  Positioned(
                    left: -(mountainOffset % 390),
                    top: 0,
                    width: 780,
                    height: 240,
                    child: SvgPicture.string(_mountainsSvg, fit: BoxFit.fill),
                  ),
                  // Palmas (paralaje 3,8 s).
                  Positioned(
                    left: -(palmOffset % 390),
                    top: 0,
                    width: 780,
                    height: 240,
                    child: SvgPicture.string(_palmsSvg, fit: BoxFit.fill),
                  ),
                  // Carretera — línea superior estática.
                  Positioned.fill(
                    child: SvgPicture.string(_roadMainSvg, fit: BoxFit.fill),
                  ),
                  // Carretera — guiones (paralaje 1,05 s).
                  Positioned(
                    left: -(roadOffset % 390),
                    top: 0,
                    width: 780,
                    height: 240,
                    child: SvgPicture.string(_roadDashesSvg, fit: BoxFit.fill),
                  ),
                  // Ómnibus: cuerpo (bouncing) + ruedas (no bouncing).
                  Positioned(
                    left: busX,
                    top: 92,
                    child: SizedBox(
                      width: 305,
                      height: 100,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Chasis con micro-suspensión.
                          Transform.translate(
                            offset: Offset(0, bounceY),
                            child: SvgPicture.string(
                              _busBodySvg,
                              fit: BoxFit.fill,
                            ),
                          ),
                          // Rueda trasera — centro en (78.5, 80) del bus.
                          Positioned(
                            left: 78.5 - 15,
                            top: 80 - 15,
                            child: _buildWheel(wheelAngle),
                          ),
                          // Rueda delantera — centro en (232.5, 80) del bus.
                          Positioned(
                            left: 232.5 - 15,
                            top: 80 - 15,
                            child: _buildWheel(wheelAngle),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWheel(double angle) {
    return Transform.rotate(
      angle: angle,
      child: SizedBox(
        width: 30,
        height: 30,
        child: SvgPicture.string(_wheelSvg, fit: BoxFit.fill),
      ),
    );
  }

  // ── Logo final con drop-shadow (aproximación CSS) ──────────────────

  Widget _buildFinalLogo() {
    // CSS: drop-shadow(0 6px 24px rgba(0,0,0,0.25))
    // Flutter: silueta negra + blur + offset + opacidad, detrás del logo.
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Transform.translate(
          offset: const Offset(0, 6),
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Opacity(
              opacity: 0.25,
              child: const PedrocarrWordmark(
                height: 54,
                color: Colors.black,
              ),
            ),
          ),
        ),
        const PedrocarrWordmark(
          height: 54,
          color: _white,
        ),
      ],
    );
  }

  // ── Pie de carga ───────────────────────────────────────────────────

  Widget _buildBottomLoading(double pct) {
    // Fade-out del pie cuando la animación termina (100 %).
    final bottomOpacity = pct >= 100 ? 0.0 : 1.0;

    String statusText;
    if (pct < 35) {
      statusText = 'Iniciando recorrido...';
    } else if (pct < 75) {
      statusText = 'Conectando rutas por Cuba...';
    } else if (pct < 95) {
      statusText = 'Preparando tu viaje...';
    } else {
      statusText = 'Listo';
    }

    final progress = (pct / 100).clamp(0.0, 1.0);
    final percentText = '${pct.floor()}%';

    return AnimatedOpacity(
      opacity: bottomOpacity,
      duration: _footerFadeDuration,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Barra de progreso (230 px, 4 px de alto, pill).
            SizedBox(
              width: 230,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  backgroundColor: _white.withOpacity(0.2),
                  valueColor: const AlwaysStoppedAnimation<Color>(_white),
                ),
              ),
            ),
            const SizedBox(height: 10),
            // Estado + porcentaje.
            SizedBox(
              width: 230,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    statusText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: _white.withOpacity(0.75),
                    ),
                  ),
                  Text(
                    percentText,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _white,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
