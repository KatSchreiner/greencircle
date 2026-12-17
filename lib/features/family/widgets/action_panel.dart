import 'package:material_ui/material_ui.dart';
import 'package:greencircle/core/theme/app_colors.dart';

class ActionPanel extends StatelessWidget {
  const ActionPanel({
    super.key,
    required this.canListenAround,
    required this.isPlacingZone,
    required this.movingZoneId,
    required this.onSignal,
    required this.onChat,
    required this.onListen,
    required this.onZoneToggle,
  });

  final bool canListenAround;
  final bool isPlacingZone;
  final String? movingZoneId;
  final VoidCallback onSignal;
  final VoidCallback onChat;
  final VoidCallback onListen;
  final VoidCallback onZoneToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        const BorderRadius.vertical(bottom: Radius.circular(20)),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 12),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _ActionButton(
              icon: Icons.notifications_active_rounded,
              label: 'Сигнал',
              onTap: onSignal,
            ),
          ),
          Expanded(
            child: _ActionButton(
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Чат',
              onTap: onChat,
            ),
          ),
          Expanded(
            child: _ActionButton(
              icon: Icons.hearing_rounded,
              label: 'Слушать',
              isEnabled: canListenAround,
              onTap: canListenAround ? onListen : null,
            ),
          ),
          Expanded(
            child: _ActionButton(
              icon: isPlacingZone || movingZoneId != null
                  ? Icons.shield
                  : Icons.shield_outlined,
              label: isPlacingZone
                  ? 'Выбери точку…'
                  : movingZoneId != null
                  ? 'Переноси…'
                  : 'Зона',
              isActive: isPlacingZone || movingZoneId != null,
              onTap: onZoneToggle,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isEnabled = true,
    this.isActive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool isEnabled;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final Color color;
    if (!isEnabled) {
      color = Colors.black26;
    } else {
      color = AppColors.primaryText;
    }

    return GestureDetector(
      onTap: isEnabled ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: isActive
                ? AppColors.mint.withValues(alpha: 0.35)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 24, color: color),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
