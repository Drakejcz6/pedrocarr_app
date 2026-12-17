/// Mensaje del formulario de contacto.
class ContactMessageModel {
  final String name;
  final String email;
  final String phone;
  final String message;

  const ContactMessageModel({
    required this.name,
    required this.email,
    required this.phone,
    required this.message,
  });

  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        'email': email.trim(),
        'phone': phone.trim(),
        'message': message.trim(),
      };
}
