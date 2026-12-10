import 'package:material_ui/material_ui.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';

import 'package:greencircle/features/auth/screens/code_input_screen.dart';
import 'package:greencircle/core/services/resend_timer_service.dart';
import 'package:greencircle/features/family/screens/family_code_screen.dart';
import 'package:greencircle/core/theme/app_colors.dart';

class PhoneInputScreen extends StatefulWidget {
  const PhoneInputScreen({super.key});

  @override
  State<PhoneInputScreen> createState() => _PhoneInputScreenState();
}

class _PhoneInputScreenState extends State<PhoneInputScreen> {
  final controller = TextEditingController();

  final maskFormatter = MaskTextInputFormatter(
    mask: '+7 (###) ###-##-##',
    filter: {"#": RegExp(r'[0-9]')},
    type: MaskAutoCompletionType.lazy,
  );

  @override
  void initState() {
    super.initState();

    const initialText = '+7 (';
    controller.text = initialText;
    maskFormatter.formatEditUpdate(
      const TextEditingValue(),
      TextEditingValue(text: initialText),
    );
    controller.selection =
    const TextSelection.collapsed(offset: initialText.length);

    controller.addListener(_onPhoneChanged);
  }

  void _onPhoneChanged() {
    if (!controller.text.startsWith('+7 (')) {
      controller.text = '+7 (';
      controller.selection = const TextSelection.collapsed(offset: 4);
    }
    setState(() {});
  }

  @override
  void dispose() {
    controller.removeListener(_onPhoneChanged);
    controller.dispose();
    super.dispose();
  }

  bool get isPhoneComplete => maskFormatter.getUnmaskedText().length == 10;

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
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Добавьте номер телефона',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'чтобы держать самых близких в одном круге',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.darkGray,
                ),
              ),

              const SizedBox(height: 32),

              TextField(
                controller: controller,
                inputFormatters: [maskFormatter],
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: 'Номер телефона',
                  hintText: '+7 (___) ___-__-__',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: const BorderSide(color: AppColors.mint, width: 2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding:
                  const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                ),
              ),

              const SizedBox(height: 24),

              ValueListenableBuilder<int>(
                valueListenable: ResendTimerService.instance.secondsLeft,
                builder: (context, secondsLeft, _) {
                  final canResend = secondsLeft <= 0;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryText,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        onPressed: isPhoneComplete && canResend
                            ? () {
                          ResendTimerService.instance.start();
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CodeInputScreen(
                                phoneNumber: maskFormatter.getMaskedText(),
                              ),
                            ),
                          );
                        }
                            : null,
                        child: const Text(
                          'Получить код',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),

                      if (!canResend)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Text(
                            'Отправить повторно через $secondsLeft сек',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.darkGray,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),

              const Spacer(),

              TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const FamilyCodeScreen()),
                  );
                },
                child: const Text(
                  'Войти по коду семьи',
                  style: TextStyle(
                    color: AppColors.mint,
                    fontSize: 14,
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
}
