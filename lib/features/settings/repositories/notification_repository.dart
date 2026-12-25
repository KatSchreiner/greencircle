import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/notification_event.dart';

/// Хранилище событий ленты уведомлений.
/// Сохраняется в SharedPreferences, переживает перезапуск,
/// держит последние 100 событий — старше в трекере не нужно
class NotificationRepository extends ChangeNotifier {
  static const _key = 'notification_events';

  static const _limit = 100;

  final List<NotificationEvent> _events = [];

  /// Новые сверху
  List<NotificationEvent> get events => List.unmodifiable(_events);

  int get unreadCount =>
      _events.fold(0, (acc, e) => acc + (e.isRead ? 0 : 1));

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) {
      return;
    }

    try {
      final list = jsonDecode(raw) as List<dynamic>;
      _events
        ..clear()
        ..addAll([
          for (final item in list)
            NotificationEvent.fromJson(item as Map<String, dynamic>),
        ]);
    } catch (_) {
      _events.clear(); // повреждённые данные игнорируем
    }
  }

  void add(NotificationEventType type, String text) {
    _events.insert(
      0,
      NotificationEvent(
        id: 'evt_${DateTime.now().millisecondsSinceEpoch}',
        type: type,
        text: text,
        timestamp: DateTime.now(),
      ),
    );

    if (_events.length > _limit) {
      _events.removeRange(_limit, _events.length);
    }

    _save();
    notifyListeners();
  }

  void markAllRead() {
    var changed = false;
    for (final event in _events) {
      if (!event.isRead) {
        event.isRead = true;
        changed = true;
      }
    }
    if (changed) {
      _save();
      notifyListeners();
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode([for (final event in _events) event.toJson()]),
    );
  }
}
