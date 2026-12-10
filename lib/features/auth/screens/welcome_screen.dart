import 'package:material_ui/material_ui.dart';
import 'package:greencircle/core/theme/app_colors.dart';
import 'package:greencircle/features/auth/screens/phone_input_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Добро пожаловать в',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  color: AppColors.primaryText,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Зелёный круг',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: AppColors.mint,
                ),
              ),

              const SizedBox(height: 24),

              Image.asset(
                'assets/images/green_circle.png',
                width: 160,
                height: 160,
                fit: BoxFit.contain,
              ),

              const SizedBox(height: 24),

              Text(
                'Знай, что у близких всё хорошо —\nдержи их в своём круге',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w400,
                  color: AppColors.darkGray,
                  height: 1.4,
                ),
              ),

              const SizedBox(height: 150),

              const Text(
                'Давайте создадим аккаунт —\nэто займёт минуту',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: AppColors.darkGray,
                ),
              ),

              const SizedBox(height: 16),

              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryText,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const PhoneInputScreen()),
                  );
                },
                child: const Text(
                  'Создать аккаунт',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),

            ],
          ),
        ),
      ),
    );
  }
}