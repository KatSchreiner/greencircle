import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:greencircle/core/theme/app_colors.dart';
import 'package:greencircle/features/family/screens/family_circle_screen.dart';

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  PermissionStatus? _locationStatus;
  PermissionStatus? _notificationStatus;

  bool get _locationGranted => _locationStatus == PermissionStatus.granted;

  bool get _notificationsGranted =>
      _notificationStatus == PermissionStatus.granted;

  bool get _canContinue => true;

  Future<void> _requestLocation() async {
    final status = await Permission.locationWhenInUse.request();
    setState(() {
      _locationStatus = status;
    });
  }

  Future<void> _requestNotifications() async {
    final status = await Permission.notification.request();
    setState(() {
      _notificationStatus = status;
    });
  }

  void _onContinue() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const FamilyCircleScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          color: AppColors.primaryText,
          onPressed: () => Navigator.pop(context),
        ),
      ),

      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Разрешите приложению',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'без этого не будут работать карта и уведомления',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.darkGray,
                ),
              ),

              const SizedBox(height: 32),

              _buildPermissionTile(
                icon: Icons.location_on,
                title: 'Геолокация',
                subtitle: 'Близкие будут видеть вас на карте',
                status: _locationStatus,
                onTap: _requestLocation,
              ),

              const SizedBox(height: 16),

              _buildPermissionTile(
                icon: Icons.notifications_none,
                title: 'Уведомления',
                subtitle: 'Сообщим, когда близкий пришёл или ушёл',
                status: _notificationStatus,
                onTap: _requestNotifications,
              ),

              const SizedBox(height: 16),

              const Text(
                'Разрешения можно изменить позже в настройках',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.darkGray,
                ),
              ),

              const Spacer(),

              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryText,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: _onContinue,
                child: const Text(
                  'Продолжить',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
              ),

              const SizedBox(height: 16),

            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPermissionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required PermissionStatus? status,
    required VoidCallback onTap,
  }) {
    Widget trailing;

    if (status == null) {
      trailing = FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.mint,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onPressed: onTap,
        child: const Text(
          'Разрешить',
          style: TextStyle(fontSize: 14, color: Colors.white),
        ),
      );
    } else if (status == PermissionStatus.granted) {
      trailing = const Icon(
        Icons.check_circle,
        color: AppColors.mint,
        size: 28,
      );
    } else {
      trailing = GestureDetector(
        onTap: onTap,
        child: const Icon(
          Icons.cancel,
          color: AppColors.darkGray,
          size: 28,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightGray,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: status == PermissionStatus.granted
              ? AppColors.mint
              : Colors.transparent,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.mint),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: AppColors.primaryText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.darkGray,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }
}
