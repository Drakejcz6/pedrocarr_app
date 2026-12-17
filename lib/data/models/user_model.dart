import '../../core/utils/json_utils.dart';

/// Usuario autenticado de PEDROCARR.
class UserModel {
  final String id;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String documentNumber;
  final String genre;

  const UserModel({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.phone = '',
    this.documentNumber = '',
    this.genre = '',
  });

  String get fullName {
    if (firstName.isEmpty && lastName.isEmpty) return 'Usuario';
    if (firstName.isEmpty) return lastName;
    if (lastName.isEmpty) return firstName;
    return '$firstName $lastName';
  }

  /// Iniciales para el avatar.
  String get initials {
    if (firstName.isEmpty && lastName.isEmpty) return 'U';
    final f = firstName.isNotEmpty ? firstName[0] : '';
    final l = lastName.isNotEmpty ? lastName[0] : '';
    return '$f$l'.toUpperCase();
  }

  /// Crea una copia del modelo modificando solo los campos provistos.
  UserModel copyWith({
    String? id,
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    String? documentNumber,
    String? genre,
  }) {
    return UserModel(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      documentNumber: documentNumber ?? this.documentNumber,
      genre: genre ?? this.genre,
    );
  }

  factory UserModel.fromJson(Map<String, dynamic> j) {
    return UserModel(
      id: JsonUtils.str(j, ['id', 'user_id', 'uuid']),
      firstName: JsonUtils.pickStr(
          j, [], ['first_name', 'firstName', 'nombre', 'name', 'nombres']),
      lastName: JsonUtils.pickStr(
          j, [], ['last_name', 'lastName', 'apellido', 'apellidos']),
      email: JsonUtils.str(j, ['email', 'correo', 'mail']),
      phone: JsonUtils.str(j, ['phone', 'telefono', 'movil']),
      documentNumber: JsonUtils.str(j, [
        'document_number',
        'FirstDocumentValue',
        'FirstDocumentNumber',
        'ci',
        'carnet',
        'documento',
      ]),
      genre: JsonUtils.str(j, ['genre', 'sexo', 'gender']),
    );
  }

  /// Nombre simple desde el mapa completo (cuando el backend combina).
  factory UserModel.empty() => const UserModel(
        id: '',
        firstName: 'Usuario',
        lastName: '',
        email: '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'first_name': firstName,
        'last_name': lastName,
        'email': email,
        'phone': phone,
        'document_number': documentNumber,
        'genre': genre,
      };
}
