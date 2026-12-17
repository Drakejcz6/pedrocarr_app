import '../../core/utils/json_utils.dart';

/// Destino de viaje con imagen del CDN y precio "desde".
class DestinationModel {
  final int id;
  final String name;
  final String description;
  final String imagePath;

  /// Precio de referencia "desde" (0 si el backend no lo envía).
  final double priceFrom;

  const DestinationModel({
    required this.id,
    required this.name,
    this.description = '',
    this.imagePath = '',
    this.priceFrom = 0,
  });

  @override
  String toString() => name;

  factory DestinationModel.fromJson(Map<String, dynamic> j) {
    final province = JsonUtils.map(j, ['Province']);
    return DestinationModel(
      id: JsonUtils.integer(j, ['id', 'destination_id', 'destinationId', 'value']),
      name: JsonUtils.localized(j, ['name', 'nombre', 'label', 'title']),
      description: province.isNotEmpty
          ? JsonUtils.localized(province, ['name'])
          : JsonUtils.localized(
              j, ['description', 'descripcion', 'subtitle']),
      imagePath: JsonUtils.str(j, ['image', 'image_path', 'imagen', 'photo', 'url_image']),
      priceFrom: JsonUtils.real(j, ['price', 'price_from', 'desde', 'min_price', 'amount']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'image': imagePath,
        'price_from': priceFrom,
      };
}
