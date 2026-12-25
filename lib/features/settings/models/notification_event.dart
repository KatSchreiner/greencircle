/// Тип события для ленты уведомлений
enum NotificationEventType { zoneEnter, zoneExit }

/// Событие в ленте уведомлений: вход или выход из зоны
class NotificationEvent {
  NotificationEvent({
    required this.id,
    required this.type,
    required this.text,
    required this.timestamp,
    this.isRead = false,
  });

  final String id;
  final NotificationEventType type;
  final String text;
  final DateTime timestamp;

  bool isRead;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'text': text,
    'ts': timestamp.millisecondsSinceEpoch,
    'read': isRead,
  };

  factory NotificationEvent.fromJson(Map<String, dynamic> json) =>
      NotificationEvent(
        id: json['id'] as String,
        type: NotificationEventType.values.firstWhere(
              (t) => t.name == json['type'],
          orElse: () => NotificationEventType.zoneEnter,
        ),
        text: json['text'] as String,
        timestamp: DateTime.fromMillisecondsSinceEpoch(json['ts'] as int),
        isRead: json['read'] as bool? ?? false,
      );
}
