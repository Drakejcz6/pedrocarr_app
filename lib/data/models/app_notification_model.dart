/// Tipo de notificación local.
enum AppNotificationType { general, confirmation, reminder }

extension AppNotificationTypeLabel on AppNotificationType {
  String get key {
    switch (this) {
      case AppNotificationType.general:
        return 'general';
      case AppNotificationType.confirmation:
        return 'confirmation';
      case AppNotificationType.reminder:
        return 'reminder';
    }
  }

  static AppNotificationType fromKey(String? raw) {
    switch (raw) {
      case 'confirmation':
        return AppNotificationType.confirmation;
      case 'reminder':
        return AppNotificationType.reminder;
      default:
        return AppNotificationType.general;
    }
  }
}

/// Notificación guardada en el historial local de la app.
class AppNotificationModel {
  final String id;
  final String title;
  final String body;
  final AppNotificationType type;
  final DateTime createdAt;

  const AppNotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.createdAt,
  });

  factory AppNotificationModel.fromJson(Map<String, dynamic> j) {
    return AppNotificationModel(
      id: j['id']?.toString() ?? '',
      title: j['title']?.toString() ?? '',
      body: j['body']?.toString() ?? '',
      type: AppNotificationTypeLabel.fromKey(j['type']?.toString()),
      createdAt: DateTime.tryParse(j['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'type': type.key,
        'created_at': createdAt.toIso8601String(),
      };
}
