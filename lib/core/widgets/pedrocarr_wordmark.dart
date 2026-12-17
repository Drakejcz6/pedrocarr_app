import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

// ─────────────────────────────────────────────────────────────────────
//  Path "P" del wordmark oficial (icono de marca).
//  Reutilizado por PedrocarrMark (badge cuadrado) y PedrocarrWordmark.
//  Es el primer <path> del SVG oficial (viewBox 0 0 2707 536).
// ─────────────────────────────────────────────────────────────────────
const String _kPedrocarrPPath =
    'M208.759 214.569V191.604L261.272 226.006L208.726 260.443V239.137'
    'C188.183 238.532 91.9495 240.606 90.8281 335.18V424.494H172.305V340.394'
    'H198.925C214.359 340.581 229.71 338.112 244.306 333.094'
    'C257.524 328.497 269.549 321.008 279.505 311.172'
    'C289.635 300.949 297.405 288.633 302.268 275.087'
    'C307.65 260.779 310.341 244.333 310.341 225.748V224.862'
    'C310.341 206.57 307.65 190.497 302.268 176.645'
    'C296.885 162.793 289.41 151.276 279.841 142.096'
    'C269.995 132.79 258.218 125.768 245.349 121.531'
    'C231.893 116.934 217.005 114.642 200.686 114.657'
    'H90.8281V118.526C91.8598 213.156 188.16 215.23 208.737 214.602';

/// Wordmark completo de PEDROCARR: logo "P" + "EDROCARR".
///
/// SVG vectorial con 9 paths (icono P + 8 letras). Aspect ratio
/// original 2707/536 ≈ 5.05 (muy ancho — pensado para cabeceras
/// horizontales, no para badges circulares).
///
/// Uso típico:
/// ```dart
/// const PedrocarrWordmark(height: 32)                    // cabecera
/// const PedrocarrWordmark(height: 24, color: Colors.white)
/// ```
class PedrocarrWordmark extends StatelessWidget {
  const PedrocarrWordmark({
    super.key,
    this.height = 32,
    this.color = Colors.white,
  });

  /// Altura del wordmark. El ancho se calcula automáticamente
  /// manteniendo el aspect ratio (~5.05×).
  final double height;

  /// Color de relleno. Por defecto blanco (tema oscuro).
  final Color color;

  /// SVG oficial completo (viewBox="0 0 2707 536", 9 paths).
  /// Reutiliza el path "P" desde [_kPedrocarrPPath] para evitar
  /// duplicación con [PedrocarrMark].
  static const String _svg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 2707 536" fill="none">
  <path d="$_kPedrocarrPPath" fill="white"/>
  <path d="M540.968 196.661V120.073H346.965V424.494H541.999V347.526H426.479V306.686H532.053V234.753H426.479V196.661H540.968Z" fill="white"/>
  <path d="M804.898 158.95C777.088 132.901 739.086 120.062 690.745 120.062H603.012V424.494H690.084C737.034 424.494 775.081 410.881 803.518 383.688C832.322 356.462 846.72 318.744 846.712 270.534C846.712 221.935 832.662 184.606 804.898 158.95ZM692.136 343.242H683.905V200.54H692.136C736.989 200.54 764.462 224.256 764.462 272.866C764.462 319.963 736.339 343.242 692.136 343.242Z" fill="white"/>
  <path d="M1121.63 219.984C1121.63 186.938 1111.68 162.067 1091.45 145.337C1071.22 128.606 1044.85 120.062 1011.93 120.062H902.934V424.494H984.163V323.035H992.742L1042.84 424.494H1130.92L1071.92 307.471C1105.17 291.537 1121.63 262.371 1121.63 220.006M1009.49 251.112H984.163V194.709H1009.88C1031.18 194.709 1041.77 204.05 1041.77 223.101C1041.77 239.809 1031.15 251.135 1009.54 251.135" fill="white"/>
  <path d="M1309.49 114.612C1270.06 114.612 1236.12 129.784 1208.35 160.509C1180.59 190.785 1166.54 228.148 1166.54 272.093C1166.54 316.038 1180.25 353.345 1207.68 383.689C1235.45 413.965 1269.03 429.17 1308.78 429.17C1348.53 429.17 1382.15 413.999 1409.57 383.285C1437.33 352.583 1451.06 315.231 1451.06 270.927C1451.06 226.993 1437.34 189.675 1409.93 159.724C1382.83 129.784 1349.25 114.612 1309.5 114.612M1351.65 323.798C1340.32 338.589 1325.94 345.956 1309.14 345.956C1292.34 345.956 1277.97 338.589 1266.3 323.798C1254.97 309.019 1249.17 291.548 1249.17 271.689C1249.17 251.831 1254.99 234.371 1266.32 219.985C1277.98 205.205 1292.36 197.838 1309.15 197.838C1325.94 197.838 1340 205.205 1351.31 219.985C1362.98 234.371 1368.79 251.864 1368.79 271.689C1368.79 291.515 1362.98 309.019 1351.66 323.798" fill="white"/>
  <path d="M1632.67 345.182C1615.85 345.182 1601.82 338.174 1590.85 323.798C1579.89 309.422 1574.39 292.311 1574.39 271.689C1574.39 251.068 1579.88 233.979 1590.85 219.603C1602.16 205.228 1615.87 198.219 1632.67 198.219C1656.66 198.219 1674.16 212.214 1684.77 240.202L1755.72 202.077C1747.6 177.735 1732.6 156.27 1712.53 140.28C1691.96 123.157 1665.58 114.59 1633.71 114.59C1592.91 114.59 1558.98 129.762 1531.9 160.486C1504.82 191.211 1491.47 228.125 1491.47 272.071C1491.47 317.563 1504.82 355.263 1531.57 384.821C1558.63 414.369 1591.87 429.148 1632 429.148C1663.86 429.148 1690.61 420.581 1711.86 403.873C1733.43 386.761 1748.19 365.747 1756.71 340.887L1685.42 302.392C1675.28 330.795 1657.75 345.182 1632.67 345.182Z" fill="white"/>
  <path d="M1874.38 120.062L1772.58 424.494H1857.58L1870.95 380.952H1963.84L1977.9 424.494H2063.94L1962.13 120.062H1874.38ZM1891.2 309.803L1917.93 221.935L1944.68 309.803H1891.2Z" fill="white"/>
  <path d="M2322.74 219.984C2322.74 186.938 2312.8 162.067 2292.57 145.337C2272.34 128.606 2245.96 120.062 2213.04 120.062H2104.05V424.494H2185.28V323.035H2193.85L2243.9 424.494H2331.98L2273.03 307.471C2306.28 291.537 2322.74 262.371 2322.74 220.006M2210.61 251.112H2185.23V194.709H2210.94C2232.25 194.709 2242.84 204.05 2242.84 223.101C2242.84 239.809 2232.22 251.135 2210.61 251.135" fill="white"/>
  <path d="M2553.77 307.471C2587.01 291.537 2603.47 262.371 2603.47 220.007C2603.47 186.961 2593.52 162.089 2573.29 145.359C2553.06 128.629 2526.7 120.084 2493.78 120.084H2384.77V424.494H2466.01V323.035H2474.58L2524.63 424.494H2612.72L2553.77 307.471ZM2491.39 251.09H2466.01V194.709H2491.73C2513.03 194.709 2523.61 204.05 2523.61 223.101C2523.61 239.809 2512.99 251.135 2491.39 251.135" fill="white"/>
</svg>''';

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: AspectRatio(
        aspectRatio: 2707 / 536,
        child: SvgPicture.string(
          _svg,
          fit: BoxFit.contain,
          semanticsLabel: 'PEDROCARR',
          colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
        ),
      ),
    );
  }
}

/// Icono "P" cuadrado de PEDROCARR — para badges compactos (40×40
/// en headers de secciones como "Mis viajes").
///
/// Usa el primer path del wordmark oficial centrado en un viewBox
/// cuadrado (`25 95 350 350`), con fondo navy `#141E33`, border radius
/// 12 (`rounded-md`) y borde opcional. Replica exactamente el badge
/// del mockup HTML.
///
/// Uso típico:
/// ```dart
/// PedrocarrMark(size: 40, borderColor: AppColors.outline.withOpacity(0.8))
/// ```
class PedrocarrMark extends StatelessWidget {
  const PedrocarrMark({
    super.key,
    this.size = 40,
    this.color = Colors.white,
    this.backgroundColor = const Color(0xFF141E33),
    this.borderRadius = 12,
    this.borderColor,
  });

  /// Lado del cuadrado (ancho = alto).
  final double size;

  /// Color del icono "P".
  final Color color;

  /// Fondo del badge. Por defecto el navy `#141E33` del diseño.
  final Color backgroundColor;

  /// Radio de las esquinas (`12` = `rounded-md` del mockup).
  final double borderRadius;

  /// Color del borde (opcional). Si es `null`, no se dibuja borde.
  final Color? borderColor;

  /// SVG con viewBox cuadrado que centra el path "P" del wordmark.
  /// Idéntico al `<svg viewBox="25 95 350 350">` del HTML mockup.
  static const String _svg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="25 95 350 350">
  <path d="$_kPedrocarrPPath" fill="white"/>
</svg>''';

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: borderColor == null
            ? null
            : Border.all(color: borderColor!, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: SvgPicture.string(
        _svg,
        fit: BoxFit.contain,
        semanticsLabel: 'PEDROCARR',
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      ),
    );
  }
}
