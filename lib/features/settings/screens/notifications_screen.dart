import 'package:material_ui/material_ui.dart';

import 'package:greencircle/core/theme/app_colors.dart';
import 'package:greencircle/features/settings/models/notification_event.dart';
import 'package:greencircle/features/settings/repositories/notification_repository.dart';

/// Лента уведомлений: события зон (вход, выход) и позже — SOS,
/// звук вокруг и прочее с бэкенда. Непрочитанные подсвечены мятным,
/// при открытии экрана всё помечается прочитанным
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.repository});

  final NotificationRepository repository;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _formatTime(DateTime time) {
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// «14:05» или «вчера, 21:30»
  String _formatStamp(DateTime time) {
    final now = DateTime.now();
    final isToday = time.year == now.year &&
        time.month == now.month &&
        time.day == now.day;
    return isToday ? _formatTime(time) : 'вчера, ${_formatTime(time)}';
  }

  IconData _iconFor(NotificationEventType type) {
    return switch (type) {
      NotificationEventType.zoneEnter => Icons.shield_outlined,
      NotificationEventType.zoneExit => Icons.shield_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: AppColors.primaryText,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Expanded(
                    child: Text(
                      'Уведомления',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryText,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListenableBuilder(
                listenable: widget.repository,
                builder: (context, _) {
                  final events = widget.repository.events;

                  if (events.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.notifications_none_rounded,
                              size: 48,
                              color: Colors.black38,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Тут появятся события про зоны: '
                                  'кто вошёл, кто вышел',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.black45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    itemCount: events.length,
                    itemBuilder: (context, index) {
                      return _buildNotificationCard(events[index]);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationCard(NotificationEvent event) {
    final icon = _iconFor(event.type);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        // Непрочитанное событие — мятная подложка,
        // прочитанное — обычная белая карточка
        color: event.isRead
            ? Colors.white
            : AppColors.mint.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 6),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.mint.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: AppColors.primaryText),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.text,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _formatStamp(event.timestamp),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.primaryText,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _formatTime(event.timestamp),
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.black38,
                ),
              ),
              // Точка непрочитанного — справа под временем,
              // как договаривались: бейдж в шапке экрана «Мой круг»,
              // здесь только метка на карточке
              if (!event.isRead)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 6),
                  decoration: const BoxDecoration(
                    color: AppColors.mint,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
