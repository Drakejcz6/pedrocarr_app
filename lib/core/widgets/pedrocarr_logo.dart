import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Logo de PEDROCARR (solo la "P" con el diseño de bus/carretera).
///
/// SVG vectorial (path original del wordmark) con viewBox recortado
/// al icono. Aspect ratio ~0.713 (ancho/alto), se ajusta dentro del
/// cuadrado definido por [size].
///
/// Uso típico:
/// ```dart
/// const PedrocarrLogo(size: 24)              // badge circular
/// const PedrocarrLogo(size: 48, color: AppColors.primary)
/// ```
class PedrocarrLogo extends StatelessWidget {
  const PedrocarrLogo({
    super.key,
    this.size = 32,
    this.color = Colors.white,
  });

  /// Bounding box cuadrado (la P se ajusta dentro preservando el
  /// aspect ratio original: se renderiza a [size] de alto y
  /// `size * 0.713` de ancho, centrada horizontalmente).
  final double size;

  /// Color de relleno. Por defecto blanco (tema oscuro).
  /// Se aplica con [ColorFilter.mode] + [BlendMode.srcIn], así que
  /// cualquier opacidad/color del SVG original queda sustituida.
  final Color color;

  /// Primer path del wordmark oficial (la "P") con viewBox="88 112 224 314"
  /// — 2 px de margen alrededor del icono.
  static const String _svg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="88 112 224 314">
  <path d="M208.759 214.569V191.604L261.272 226.006L208.726 260.443V239.137C188.183 238.532 91.9495 240.606 90.8281 335.18V424.494H172.305V340.394H198.925C214.359 340.581 229.71 338.112 244.306 333.094C257.524 328.497 269.549 321.008 279.505 311.172C289.635 300.949 297.405 288.633 302.268 275.087C307.65 260.779 310.341 244.333 310.341 225.748V224.862C310.341 206.57 307.65 190.497 302.268 176.645C296.885 162.793 289.41 151.276 279.841 142.096C269.995 132.79 258.218 125.768 245.349 121.531C231.893 116.934 217.005 114.642 200.686 114.657H90.8281V118.526C91.8598 213.156 188.16 215.23 208.737 214.602" fill="white"/>
</svg>''';

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: SvgPicture.string(
        _svg,
        fit: BoxFit.contain,
        semanticsLabel: 'PEDROCARR',
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      ),
    );
  }
}
