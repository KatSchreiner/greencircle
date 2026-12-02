import 'package:material_ui/material_ui.dart';
import 'screens/welcome_screen.dart';

void main() {
  runApp(const GreenCircleApp());
}

class GreenCircleApp extends StatelessWidget {
  const GreenCircleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GreenCircle',
      theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
      home: const WelcomeScreen(),
    );
  }
}
