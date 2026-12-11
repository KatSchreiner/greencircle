import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:greencircle/features/auth/screens/role_and_name_screen.dart';
import 'package:greencircle/core/services/resend_timer_service.dart';
import 'package:greencircle/core/theme/app_colors.dart';

class CodeInputScreen extends StatefulWidget {
  const CodeInputScreen({
    super.key,
    required this.phoneNumber,
  });

  final String phoneNumber;

  @override
  State<CodeInputScreen> createState() => _CodeInputScreenState();
}

class _CodeInputScreenState extends State<CodeInputScreen> {
  final _codeController = TextEditingController();
  bool _hasError = false;

  bool get _isCodeComplete => _codeController.text.length == 6;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _submit() {
    // Пока заглушка — здесь будет проверка кода через API.
    // При ошибке: setState(() => _hasError = true); _codeController.clear();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const RoleAndNameScreen()),
    );
  }

  void _onCodeChanged(String value) {
    if (_hasError) {
      setState(() => _hasError = false);
    }
    setState(() {});
    if (value.length == 6) {
      _submit();
    }
  }

  void _resendCode() {
    // Пока заглушка — здесь будет запрос к API
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Код отправлен повторно')),
    );
    ResendTimerService.instance.start();
  }

  Widget _buildCodeCells(String code) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: List.generate(6, (index) {
        final filled = index < code.length;
        final isNext = index == code.length && !_hasError;

        return Container(
          width: 46,
          height: 56,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _hasError
                  ? Colors.red.shade400
                  : filled || isNext
                  ? AppColors.mint
                  : AppColors.lightGray,
              width: 2,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            filled ? code[index] : '',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText,
            ),
          ),
        );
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
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Введите код из SMS',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                'Код отправлен на номер ${widget.phoneNumber}',
                textAlign: TextAlign.center,
                style: const TextStyle(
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
                      maxLength: 6,
                      autofillHints: const [AutofillHints.oneTimeCode],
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
                      onChanged: _onCodeChanged,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor:
                  _isCodeComplete ? AppColors.primaryText : AppColors.lightGray,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: _isCodeComplete ? _submit : null,

                child: Text(
                  'Войти',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: _isCodeComplete ? Colors.white : Colors.grey.shade500,
                  ),
                ),
              ),

              const SizedBox(height: 16),

              ValueListenableBuilder<int>(
                valueListenable: ResendTimerService.instance.secondsLeft,
                builder: (context, secondsLeft, _) {
                  if (secondsLeft > 0) {
                    return Text(
                      'Отправить повторно через $secondsLeft сек',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.darkGray,
                      ),
                    );
                  }

                  return TextButton(
                    onPressed: _resendCode,
                    child: const Text(
                      'Отправить код повторно',
                      style: TextStyle(
                        color: AppColors.mint,
                        fontSize: 14,
                      ),
                    ),
                  );
                },
              ),

              const Spacer(),

            ],
          ),
        ),
      ),
    );
  }
}