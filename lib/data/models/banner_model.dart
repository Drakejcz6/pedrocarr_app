import '../../core/config/api_config.dart';
import '../../core/utils/json_utils.dart';

/// Banner del carrusel del inicio.
///
/// En producción llega del CMS multi-inquilino
/// (`apicustomv2.guajiritos.com/v1/front/section-type`, sección
/// `main-banner` de PEDROCARR): cada elemento trae `title{es,en}`,
/// `subTitle{es,en}`, `link` y `Files[]` con las imágenes servidas por
/// `cdncustom.guajiritos.com`.
class BannerModel {
  final String id;
  final String title;
  final String subtitle;
  final String imagePath;

  /// Enlace o id de destino al tocar el banner (opcional).
  final String link;

  const BannerModel({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.imagePath,
    this.link = '',
  });

  factory BannerModel.fromJson(Map<String, dynamic> j) {
    return BannerModel(
      id: JsonUtils.str(j, ['id', 'banner_id']),
      title: JsonUtils.localized(j, ['title', 'titulo', 'name']),
      subtitle: JsonUtils.localized(
          j, ['subtitle', 'subTitle', 'subtitulo', 'description', 'descripcion']),
      imagePath: JsonUtils.str(
          j, ['image', 'image_path', 'imagen', 'photo', 'url_image']),
      link: JsonUtils.str(j, ['link', 'url', 'destination_id']),
    );
  }

  /// Parsea un **elemento del CMS** (formato verificado en vivo para
  /// PEDROCARR): textos localizados en `title.es`/`subTitle.es` y la
  /// imagen en `Files[0].file` (ruta relativa al CDN del CMS, que se
  /// convierte a URL absoluta `https://cdncustom.guajiritos.com/{file}`).
  factory BannerModel.fromCmsElement(Map<String, dynamic> j) {
    String file = '';
    final files = j['Files'];
    if (files is List) {
      for (final raw in files) {
        if (raw is Map) {
          final f = Map<String, dynamic>.from(raw);
          final type = f['type']?.toString() ?? 'image';
          final path = f['file']?.toString() ?? '';
          if (path.isNotEmpty && (type == 'image' || type.isEmpty)) {
            file = path;
            break;
          }
        }
      }
    } else if (files is Map) {
      file = files['file']?.toString() ?? '';
    }

    final image = file.isEmpty
        ? ''
        : file.startsWith('http')
            ? file
            : '${ApiConfig.cmsCdnBase}/$file';

    return BannerModel(
      id: JsonUtils.str(j, ['id']),
      title: JsonUtils.localized(j, ['title']),
      subtitle: JsonUtils.localized(j, ['subTitle']),
      imagePath: image,
      link: JsonUtils.str(j, ['link']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'image': imagePath,
        'link': link,
      };
}
