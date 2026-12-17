import '../config/api_config.dart';

/// Construye las URLs de imágenes del CDN pasando por el proxy de
/// PEDROCARR con el ancho solicitado:
///
/// `https://www.pedrocarr.com/_img/w{width}/cdntransporte.wetransp.com/{path}`
class ImageUrlBuilder {
  ImageUrlBuilder._();

  static const String proxyBaseUrl = ApiConfig.imageProxyBase;
  static const String cdnHost = ApiConfig.cdnHost;

  /// Ej.: `buildImageUrl('destinos/habana.jpg', width: 400)` →
  /// `https://www.pedrocarr.com/_img/w400/cdntransporte.wetransp.com/destinos/habana.jpg`
  static String buildImageUrl(String? path, {int width = 800}) {
    if (path == null || path.trim().isEmpty) return '';

    // URL completa que ya apunta al CDN → se reescribe con el proxy.
    if (path.contains(cdnHost)) {
      final parts = path.split('$cdnHost/');
      final tail = parts.length > 1 ? parts.last : path;
      if (tail.isNotEmpty) {
        var clean = tail;
        while (clean.startsWith('/')) {
          clean = clean.substring(1);
        }
        return '$proxyBaseUrl/w$width/$cdnHost/$clean';
      }
    }

    // URL externa de otro host → se respeta tal cual.
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }

    // Ruta relativa del CDN → se prefija el proxy.
    var clean = path.trim();
    while (clean.startsWith('/')) {
      clean = clean.substring(1);
    }
    return '$proxyBaseUrl/w$width/$cdnHost/$clean';
  }
}
