import '../../core/utils/json_utils.dart';

/// Género del pasajero. El backend lo recibe en inglés: `female` / `male`.
enum Genre { female, male }

extension GenreLabel on Genre {
  /// Etiqueta en español para la UI.
  String get label => this == Genre.female ? 'Femenino' : 'Masculino';

  /// Valor exacto que exige la API.
  String get apiValue => this == Genre.female ? 'female' : 'male';

  static Genre fromApi(String? raw) {
    final v = raw?.toLowerCase() ?? '';
    if (v.contains('f') || v.contains('fem')) return Genre.female;
    return Genre.male;
  }
}

/// Pasajero de una reserva.
///
/// El payload oficial de `POST /reservation-group` (extraído del wizard de
/// www.pedrocarr.com) envía cada pasajero como un `Member` con EXACTAMENTE
/// estos campos:
///
/// ```json
/// {
///   "name": "...", "lastName": "...",
///   "FirstDocumentTypeId": 1,
///   "FirstDocumentValue": "12345678901",
///   "genre": "female" | "male",
///   "birthDay": "1990-05-12",
///   "FirstDocumentExpireAt": "<hoy>",
///   "PhoneCallingCodeId": 53,
///   "type": "adult", "typeAge": "adult",
///   "email": "...", "phoneNumber": "..."
/// }
/// ```
///
/// `birthDay` es imprescindible: el backend lo usa para clasificar
/// adulto/niño y aplicar el descuento de la tercera edad (65+).
class PassengerModel {
  final String firstName;
  final String lastName;

  /// Tipo del primer documento: 1 = CI (carnet de identidad).
  static const int documentTypeIdCi = 1;

  /// Prefijo telefónico oficial del wizard (Cuba).
  static const int phoneCallingCodeId = 53;

  /// Etiqueta de tipo que envía el wizard oficial para un adulto.
  static const String technicalTypeAdult = 'adult';

  /// Etiqueta de tipo para un menor (<12), coherente con el picker de
  /// búsqueda ("Niños: 2 a 11"). El backend también recibe `birthDay`
  /// y reclasifica por su cuenta; esto evita contradecirle en el payload.
  static const String technicalTypeChild = 'child';

  final String documentNumber;
  final Genre genre;
  final String phone;

  /// Fecha de nacimiento (yyyy-MM-dd para la API).
  final DateTime? birthDay;

  const PassengerModel({
    required this.firstName,
    required this.lastName,
    required this.documentNumber,
    required this.genre,
    this.phone = '',
    this.birthDay,
  });

  PassengerModel copyWith({
    String? firstName,
    String? lastName,
    String? documentNumber,
    Genre? genre,
    String? phone,
    DateTime? birthDay,
  }) {
    return PassengerModel(
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      documentNumber: documentNumber ?? this.documentNumber,
      genre: genre ?? this.genre,
      phone: phone ?? this.phone,
      birthDay: birthDay ?? this.birthDay,
    );
  }

  /// Pasajero vacío para el paso 2 del wizard.
  factory PassengerModel.empty() => const PassengerModel(
        firstName: '',
        lastName: '',
        documentNumber: '',
        genre: Genre.male,
      );

  bool get isEmpty =>
      firstName.trim().isEmpty &&
      lastName.trim().isEmpty &&
      documentNumber.trim().isEmpty;

  /// Edad en años cumplidos (o null sin `birthDay`).
  int? get age {
    final b = birthDay;
    if (b == null) return null;
    final now = DateTime.now();
    var years = now.year - b.year;
    final hadBirthday = now.month > b.month ||
        (now.month == b.month && now.day >= b.day);
    if (!hadBirthday) years--;
    return years < 0 ? null : years;
  }

  /// `type`/`typeAge` del payload según la fecha de nacimiento:
  /// adulto 12+, niño <12 (límites del picker oficial de búsqueda).
  /// Sin `birthDay` se mantiene el histórico 'adult' (el paso 2 del
  /// wizard exige la fecha, pero el payload no debe romperse por eso).
  String get technicalTypeAge {
    final a = age;
    if (a == null) return technicalTypeAdult;
    return a >= 12 ? technicalTypeAdult : technicalTypeChild;
  }

  /// `birthDay` en el formato que envía el wizard oficial (yyyy-MM-dd).
  String get birthDayApi {
    final d = birthDay;
    if (d == null) return '';
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd';
  }

  factory PassengerModel.fromJson(Map<String, dynamic> j) {
    return PassengerModel(
      firstName: JsonUtils.str(j, ['name', 'FirstName', 'first_name', 'nombre']),
      lastName: JsonUtils.str(j, ['lastName', 'LastName', 'last_name', 'apellido']),
      documentNumber: JsonUtils.str(
          j, ['FirstDocumentValue', 'FirstDocumentNumber', 'document_number', 'ci', 'carnet']),
      genre: GenreLabel.fromApi(JsonUtils.str(j, ['genre', 'genero', 'gender', 'sexo'])),
      phone: JsonUtils.str(j, ['phoneNumber', 'Phone', 'phone', 'telefono']),
      birthDay: JsonUtils.date(
          j, ['birthDay', 'birth_day', 'birthday', 'fecha_nacimiento']),
    );
  }

  /// Payload exacto del `Member` de `POST /reservation-group`
  /// (claves y valores del wizard oficial: `name`, `lastName`,
  /// `FirstDocumentValue`, `genre` en inglés, `birthDay` yyyy-MM-dd,
  /// `FirstDocumentExpireAt` = hoy y `PhoneCallingCodeId: 53`).
  Map<String, dynamic> toReservationPayload() => <String, dynamic>{
        'name': firstName.trim(),
        'lastName': lastName.trim(),
        'FirstDocumentTypeId': documentTypeIdCi, // 1 = CI
        'FirstDocumentValue': documentNumber.trim(),
        'genre': genre.apiValue, // en inglés: female / male
        if (birthDayApi.isNotEmpty) 'birthDay': birthDayApi,
        'FirstDocumentExpireAt': _todayApi(),
        'PhoneCallingCodeId': phoneCallingCodeId,
        'type': technicalTypeAge,
        'typeAge': technicalTypeAge,
        if (phone.trim().isNotEmpty) 'phoneNumber': phone.trim(),
      };

  /// Fecha de hoy en yyyy-MM-dd (el wizard oficial envía la fecha actual
  /// como `FirstDocumentExpireAt` del CI).
  static String _todayApi() {
    final now = DateTime.now();
    final mm = now.month.toString().padLeft(2, '0');
    final dd = now.day.toString().padLeft(2, '0');
    return '${now.year}-$mm-$dd';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'first_name': firstName,
        'last_name': lastName,
        'document_number': documentNumber,
        'genre': genre.apiValue,
        'phone': phone,
        'birth_day': birthDay?.toIso8601String(),
      };
}
