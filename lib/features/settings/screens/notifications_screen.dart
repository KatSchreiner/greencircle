import 'package:material_ui/material_ui.dart';

import 'package:greencircle/core/theme/app_colors.dart';

class _AppNotification {
  const _AppNotification({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.time,
    this.isDanger = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String time;
  final bool isDanger;
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final List<_AppNotification> _notifications = const [
    _AppNotification(
      icon: Icons.shield_outlined,
      title: 'Саша пришёл в школу',
      subtitle: 'Зона «Школа» — вход в 08:32',
      time: '08:32',
    ),
    _AppNotification(
      icon: Icons.battery_alert_rounded,
      title: 'Папа — низкий заряд',
      subtitle: 'Батарея телефона 23%',
      time: '12:15',
    ),
    _AppNotification(
      icon: Icons.chat_bubble_outline_rounded,
      title: 'Новое сообщение в чате',
      subtitle: 'Мама: «Всем привет! Как день проходит?»',
      time: '14:02',
    ),
    _AppNotification(
      icon: Icons.shield_outlined,
      title: 'Саша вышел из школы',
      subtitle: 'Зона «Школа» — выход в 15:05',
      time: '15:05',
    ),
    _AppNotification(
      icon: Icons.emergency_rounded,
      title: 'SOS-сигнал',
      subtitle: 'Мама нажала SOS',
      time: '16:40',
      isDanger: true,
    ),
  ];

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
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                itemCount: _notifications.length,
                itemBuilder: (context, index) {
                  final notification = _notifications[index];
                  return _buildNotificationCard(notification);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationCard(_AppNotification notification) {
    final color =
    notification.isDanger ? Colors.redAccent : AppColors.primaryText;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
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
              color: notification.isDanger
                  ? Colors.redAccent.withValues(alpha: 0.1)
                  : AppColors.mint.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(notification.icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notification.title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  notification.subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.primaryText,
                  ),
                ),
              ],
            ),
          ),
          Text(
            notification.time,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.black38,
            ),
          ),
        ],
      ),
    );
  }
}
