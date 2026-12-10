import 'package:material_ui/material_ui.dart';

import 'package:greencircle/core/theme/app_colors.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _zoneAlerts = true;
  bool _signalAlerts = true;
  bool _chatAlerts = true;
  bool _lowBatteryAlerts = false;

  void _showStub(String action) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$action — подключим, когда будет бэкенд')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          children: [
            Row(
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
                    'Настройки',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryText,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            const Text(
              'Уведомления',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.black38,
              ),
            ),
            SwitchListTile(
              value: _zoneAlerts,
              onChanged: (value) => setState(() => _zoneAlerts = value),
              title: const Text(
                'Зоны',
                style: TextStyle(fontSize: 15, color: AppColors.primaryText),
              ),
              subtitle: const Text(
                'Пришёл или вышел из безопасной зоны',
                style: TextStyle(fontSize: 12, color: Colors.black38),
              ),
            ),
            SwitchListTile(
              value: _signalAlerts,
              onChanged: (value) => setState(() => _signalAlerts = value),
              title: const Text(
                'Громкий сигнал',
                style: TextStyle(fontSize: 15, color: AppColors.primaryText),
              ),
              subtitle: const Text(
                'Когда родные зовут тебя',
                style: TextStyle(fontSize: 12, color: Colors.black38),
              ),
            ),
            SwitchListTile(
              value: _chatAlerts,
              onChanged: (value) => setState(() => _chatAlerts = value),
              title: const Text(
                'Сообщения в чате',
                style: TextStyle(fontSize: 15, color: AppColors.primaryText),
              ),
            ),
            SwitchListTile(
              value: _lowBatteryAlerts,
              onChanged: (value) => setState(() => _lowBatteryAlerts = value),
              title: const Text(
                'Низкий заряд',
                style: TextStyle(fontSize: 15, color: AppColors.primaryText),
              ),
              subtitle: const Text(
                'Если у родного осталось меньше 15%',
                style: TextStyle(fontSize: 12, color: Colors.black38),
              ),
            ),

            const SizedBox(height: 16),

            const Text(
              'Круг',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.black38,
              ),
            ),
            ListTile(
              leading: const Icon(
                Icons.group_add_outlined,
                color: AppColors.primaryText,
              ),
              title: const Text(
                'Пригласить в круг',
                style: TextStyle(fontSize: 15, color: AppColors.primaryText),
              ),
              onTap: () => _showStub('Пригласить в круг'),
            ),
            ListTile(
              leading: const Icon(
                Icons.shield_outlined,
                color: AppColors.primaryText,
              ),
              title: const Text(
                'Мои безопасные зоны',
                style: TextStyle(fontSize: 15, color: AppColors.primaryText),
              ),
              onTap: () => _showStub('Список зон'),
            ),

            const SizedBox(height: 16),

            const Text(
              'Прочее',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.black38,
              ),
            ),
            ListTile(
              leading: const Icon(
                Icons.info_outline,
                color: AppColors.primaryText,
              ),
              title: const Text(
                'О приложении',
                style: TextStyle(fontSize: 15, color: AppColors.primaryText),
              ),
              onTap: () => _showStub('О приложении'),
            ),
          ],
        ),
      ),
    );
  }
}
