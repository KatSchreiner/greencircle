import 'package:material_ui/material_ui.dart';

class SosButton extends StatelessWidget {
  const SosButton({
    super.key,
    required this.onSend,
  });

  // Вызывается после подтверждения в диалоге
  final VoidCallback onSend;

  void _confirm(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Отправить SOS?'),
        content: const Text(
          'Близким придёт сигнал тревоги с твоей геопозицией',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              onSend();
            },
            child: const Text(
              'Отправить',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(right: 16),
        child: SafeArea(
          child: GestureDetector(
            onTap: () => _confirm(context),
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Colors.redAccent,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 10),
                ],
              ),
              alignment: Alignment.center,
              child: const Text(
                'SOS',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
