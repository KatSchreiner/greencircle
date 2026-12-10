import 'package:material_ui/material_ui.dart';
import 'core/theme/app_colors.dart';
import 'features/auth/screens/welcome_screen.dart';

void main() {
  runApp(const GreenCircleApp());
}

class GreenCircleApp extends StatelessWidget {
  const GreenCircleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GreenCircle',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.mint,
        ).copyWith(
          primary: AppColors.primaryText,
          error: AppColors.danger,
        ),
        textTheme: const TextTheme().apply(
          bodyColor: AppColors.primaryText,
          displayColor: AppColors.primaryText,
        ),
      ),
      home: const WelcomeScreen(),
    );
  }
}
