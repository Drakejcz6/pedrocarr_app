import '../../core/utils/json_utils.dart';

/// Origen de viaje (provincia/terminal de salida).
///
/// Los lugares llegan de `GET /travel-place` con `name` localizado
/// (`{"es":"LA HABANA","en":null}`); se normaliza con `JsonUtils.localized`.
class OriginModel {
  final int id;
  final String name;
  final String description;

  const OriginModel({
    required this.id,
    required this.name,
    this.description = '',
  });

  @override
  String toString() => name;

  factory OriginModel.fromJson(Map<String, dynamic> j) {
    return OriginModel(
        id: JsonUtils.integer(j, ['id', 'origin_id', 'originId', 'value']),
        name: JsonUtils.localized(j, ['name', 'nombre', 'label', 'title']),
        description: JsonUtils.str(
          j,
          ['description', 'Description', 'descripcion', 'desc'],
        ));
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
      };
}
