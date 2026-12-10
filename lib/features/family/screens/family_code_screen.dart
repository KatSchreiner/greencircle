import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:greencircle/features//auth/screens/role_and_name_screen.dart';
import 'package:greencircle/core/theme/app_colors.dart';

class FamilyCodeScreen extends StatefulWidget {
  const FamilyCodeScreen({super.key});

  @override
  State<FamilyCodeScreen> createState() => _FamilyCodeScreenState();
}

class _FamilyCodeScreenState extends State<FamilyCodeScreen> {
  final _codeController = TextEditingController();

  bool get _isCodeComplete => _codeController.text.length == 8;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _joinFamily() {
    // Пока заглушка — здесь будет запрос к API
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const RoleAndNameScreen()),
    );
  }

  Widget _buildCodeCells(String code) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: List.generate(8, (index) {
        final filled = index < code.length;
        final isNext = index == code.length;

        final cell = Container(
          width: 36,
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: filled || isNext ? AppColors.mint : AppColors.lightGray,
              width: 2,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            filled ? code[index] : '',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText,
            ),
          ),
        );

        if (index == 3) {
          return Row(
            children: [cell, const SizedBox(width: 12)],
          );
        }

        return cell;
      }),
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
          padding: const EdgeInsets.symmetric(horizontal: 16),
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

              const SizedBox(height: 40),

              Stack(
                alignment: Alignment.center,
                children: [
                  _buildCodeCells(_codeController.text),

                  Positioned.fill(
                    child: TextField(
                      controller: _codeController,
                      autofocus: true,
                      showCursor: false,
                      enableInteractiveSelection: false,
                      keyboardType: TextInputType.number,
                      maxLength: 8,
                      textAlign: TextAlign.center,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      style: const TextStyle(
                        color: Colors.transparent,
                        fontSize: 22,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        counterText: '',
                        contentPadding: EdgeInsets.zero,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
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

              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}