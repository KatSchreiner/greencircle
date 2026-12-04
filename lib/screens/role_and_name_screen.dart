import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

enum UserRole { child, adult }

class RoleAndNameScreen extends StatefulWidget {
  const RoleAndNameScreen({super.key});

  @override
  State<RoleAndNameScreen> createState() => _RoleAndNameScreenState();
}

class _RoleAndNameScreenState extends State<RoleAndNameScreen> {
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
                'Кто пользуется приложением?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'это повлияет на доступные функции',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.darkGray,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
