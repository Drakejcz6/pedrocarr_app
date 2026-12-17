import 'package:dio/dio.dart';

import '../../core/config/api_config.dart';
import '../../core/network/dio_client.dart';
import '../../core/network/api_exception.dart';
import '../models/banner_model.dart';
import '../models/contact_message_model.dart';
import '../models/destination_model.dart';

/// Contenido del inicio (banners, destinos populares) y contacto.
///
/// ── VERIFICADO EN VIVO (2026-12-14) ──────────────────────────────────
/// El contenido del home NO vive en api.pedrocarr.com (`/banner-front` y
/// `/contact-front` responden 404: rutas fantasma). La web oficial lo pide
/// al CMS multi-inquilino de Guajisoft, replicado aquí llamada por llamada:
///
///  - Banners: `GET apicustomv2.guajiritos.com/v1/front/section-type`
///    con `include=Element`, `filter[$and][BusinessId][$eq]=202` y
///    `filter[$and][code][$in]=main-banner|banner` (los mismos params
///    que construye el `ApiCustomService` del bundle).
///  - Contacto: mismo endpoint con los códigos `phones|emails|address|
///    social-media` (devuelve, p. ej., teléfonos +53 50959471 y
///    +53 50903988, correo pedrocarr.srl@gmail.com, sede en Playa y
///    enlace de Facebook de PEDROCARR).
///  - Mensajes del formulario: `POST api.pedrocarr.com/v1/contact-mail`
///    (verificado: responde 400 exigiendo `.phone`).
///  - Destinos populares: `GET /landing-place` de la API principal
///    (lugares + Province).
class HomeService {
  HomeService._();

  static final HomeService instance = HomeService._();

  Dio get _dio => DioClient.dio;

  /// Cliente para el CMS (base distinta a la API principal).
  static final Dio _cmsDio = Dio(
    BaseOptions(
      baseUrl: ApiConfig.cmsBaseUrl,
      connectTimeout: ApiConfig.connectTimeout,
      receiveTimeout: ApiConfig.receiveTimeout,
      responseType: ResponseType.json,
      headers: <String, String>{
        'Accept': 'application/json',
        'fromWeb': 'true',
        'Origin': ApiConfig.origin,
      },
    ),
  );

  /// Banners del carrusel del inicio, desde el CMS oficial.
  ///
  /// Cada elemento trae `title{es,en}`, `subTitle{es,en}`, `link` y
  /// `Files[]` (las imágenes, servidas por cdncustom.guajiritos.com).
  Future<List<BannerModel>> getBanners() async {
    final sections = await _fetchSections(ApiConfig.cmsBannerCodes);
    final banners = <BannerModel>[];
    for (final section in sections) {
      for (final element
          in _elementsOf(Map<String, dynamic>.from(section))) {
        final banner = BannerModel.fromCmsElement(element);
        if (banner.imagePath.isNotEmpty || banner.title.isNotEmpty) {
          banners.add(banner);
        }
      }
    }
    return banners;
  }

  /// Datos de contacto oficiales de PEDROCARR (teléfonos, correos,
  /// dirección y redes sociales), desde el CMS.
  Future<Map<String, List<String>>> getContactInfo() async {
    final sections = await _fetchSections(ApiConfig.cmsContactCodes);
    final info = <String, List<String>>{
      'phones': <String>[],
      'emails': <String>[],
      'address': <String>[],
      'social_media': <String>[],
    };
    for (final rawSection in sections) {
      final section = Map<String, dynamic>.from(rawSection);
      final code = section['code']?.toString() ?? '';
      for (final element in _elementsOf(section)) {
        final e = Map<String, dynamic>.from(element);
        String value;
        switch (code) {
          case 'phones':
            value = _firstNonEmpty([
              _cmsLocalized(e, ['phone']),
              _cmsLocalized(e, ['name']),
            ]);
            break;
          case 'emails':
            value = _firstNonEmpty([
              _cmsLocalized(e, ['emails']),
              _cmsLocalized(e, ['name']),
            ]);
            break;
          case 'address':
            value = _firstNonEmpty([
              _cmsLocalized(e, ['address']),
              _cmsLocalized(e, ['name']),
            ]);
            break;
          default: // social-media y similares
            value = e['link']?.toString() ?? '';
        }
        if (value.isNotEmpty) {
          final key = code == 'social-media' ? 'social_media' : code;
          info.putIfAbsent(key, () => <String>[]).add(value);
        }
      }
    }
    return info;
  }

  static String _firstNonEmpty(List<String> candidates) {
    for (final c in candidates) {
      if (c.isNotEmpty) return c;
    }
    return '';
  }

  /// Secciones del CMS con los filtros EXACTOS de la web oficial.
  Future<List<dynamic>> _fetchSections(List<String> codes) async {
    final query = <String, dynamic>{
      'include': <String>['Element', 'SectionType'],
      'limit': 0,
      'offset': 0,
      'filter[\$and][BusinessId][\$eq]': ApiConfig.cmsBusinessId,
      'filter[\$and][code][\$in]': codes,
    };
    final response = await _cmsDio.get(
      ApiConfig.cmsSectionType,
      queryParameters: query,
    );
    final data = response.data;
    if (data is Map) {
      final inner = data['data'];
      if (inner is List) return inner;
    }
    return const <dynamic>[];
  }

  static List<Map<String, dynamic>> _elementsOf(Map<String, dynamic> section) {
    final raw = section['Element'];
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList(growable: false);
    }
    if (raw is Map) return <Map<String, dynamic>>[Map<String, dynamic>.from(raw)];
    return const <Map<String, dynamic>>[];
  }

  /// Texto localizado de un elemento del CMS ({es, en} o plano).
  static String _cmsLocalized(Map<String, dynamic> element, List<String> keys) {
    for (final k in keys) {
      final v = element[k];
      if (v == null) continue;
      if (v is Map) {
        final m = Map<String, dynamic>.from(v);
        final es = m['es']?.toString();
        if (es != null && es.isNotEmpty) return es;
        final en = m['en']?.toString();
        if (en != null && en.isNotEmpty) return en;
      } else {
        final s = v.toString();
        if (s.isNotEmpty) return s;
      }
    }
    return '';
  }

  /// Destinos populares del carrusel del home (`GET /landing-place`,
  /// verificado en vivo con Province incluida).
  Future<List<DestinationModel>> getPopularDestinations() async {
    final response = await _dio.get(ApiConfig.landingPlace);
    final data = response.data;
    List<dynamic> raw = [];
    if (data is List) {
      raw = data;
    } else if (data is Map) {
      final inner = data['data'] ?? data['results'];
      if (inner is List) raw = inner;
    }
    final destinations = raw
        .whereType<Map>()
        .map((m) => DestinationModel.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    return destinations.take(8).toList(growable: false);
  }

  /// Envía el formulario de contacto: `POST /contact-mail`
  /// (verificado en vivo: el backend exige al menos `phone`).
  Future<void> sendContactMessage(ContactMessageModel message) async {
    final response =
        await _dio.post(ApiConfig.contactMail, data: message.toJson());
    final status = response.statusCode;
    if (status != null && status >= 400) {
      throw ApiException.simple('No se pudo enviar el mensaje.');
    }
  }
}
