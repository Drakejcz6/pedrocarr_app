import '../../core/utils/json_utils.dart';

/// Tipo de documento para pasajeros. El backend usa id 1 = CI.
class DocumentTypeModel {
  final int id;
  final String name;

  const DocumentTypeModel({required this.id, required this.name});

  static const DocumentTypeModel ci = DocumentTypeModel(id: 1, name: 'Carnet de identidad (CI)');

  factory DocumentTypeModel.fromJson(Map<String, dynamic> j) {
    return DocumentTypeModel(
      id: JsonUtils.integer(j, ['id', 'value']),
      name: JsonUtils.str(j, ['name', 'nombre', 'label']),
    );
  }
}
