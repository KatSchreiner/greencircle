import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';

import '../theme/app_colors.dart';

class FamilyCodeScreen extends StatefulWidget {
  const FamilyCodeScreen({super.key});

  @override
  State<FamilyCodeScreen> createState() => _FamilyCodeScreenState();
}

class _FamilyCodeScreenState extends State<FamilyCodeScreen> {
  final _codeController = TextEditingController();

  final _codeFormatter = MaskTextInputFormatter(
    mask: '####-####',
    filter: {"#": RegExp(r'[0-9]')},
    type: MaskAutoCompletionType.lazy,
  );

  bool get _isCodeComplete =>
      _codeFormatter.getUnmaskedText().length == 8;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _joinFamily() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Вход по коду ${_codeFormatter.getMaskedText()}'),
      ),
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
                'Вход по коду семьи',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'введите код, который дал вам близкий человек',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.darkGray,
                ),
              ),

              const SizedBox(height: 32),

              TextField(
                controller: _codeController,
                inputFormatters: [_codeFormatter],
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Код семьи',
                  hintText: 'XXXX-XXXX',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide:
                    const BorderSide(color: AppColors.mint, width: 2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding:
                  const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                ),
              ),

              const SizedBox(height: 24),

              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _isCodeComplete
                      ? AppColors.primaryText
                      : AppColors.lightGray,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: _isCodeComplete ? _joinFamily : null,
                child: Text(
                  'Войти',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: _isCodeComplete ? Colors.white : Colors.grey.shade500,
                  ),
                ),
              ),

              const Spacer(),

              const Text(
                'Код можно получить у того,\nкто уже создал круг семьи',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.darkGray,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}